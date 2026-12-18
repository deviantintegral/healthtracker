import Foundation
import HealthCore
import HealthStore
import SwiftData

/// Why a Siri action changed nothing. Each case has the sentence Siri says.
public enum SiriActionError: Error, Equatable {
    /// The weight came from another Health source and is read-only.
    case healthWeightIsReadOnly(sourceName: String?)
    /// The spoken amount doesn't fit the food's label.
    case amountDoesntFit(name: String)
    /// The entry or weight was deleted since Siri found it.
    case notFound
    /// No food was named.
    case nothingToLog
    /// Quick calories outside the form's limits (above 0 and below 10,000
    /// per serving, at most 100 servings).
    case invalidQuickCalories

    public var message: String {
        switch self {
        case .healthWeightIsReadOnly(let sourceName): SiriAnswers.healthWeightIsReadOnly(sourceName: sourceName)
        case .amountDoesntFit(let name): SiriAnswers.amountDoesntFit(name)
        case .notFound: "I couldn’t find that anymore. It may have been deleted."
        case .nothingToLog: "Tell me which foods to log, such as “two eggs and a slice of toast”."
        case .invalidQuickCalories: "Those calories don’t look right, so I didn’t log them."
        }
    }
}

/// What Siri can do with the log, without any Siri: the intents call these
/// and turn the results into dialogs, questions and confirmations, and the
/// package tests call them directly against an in-memory store.
///
/// Every write goes through HealthStore's helpers inside
/// `ModelContext.edit(undoManager: nil)`, which saves without recording
/// undo: Siri has no window undo manager. The Health sync coordinator sees
/// the save and syncs as it does for any edit.
@MainActor
public struct SiriActions {
    public let context: ModelContext
    public let now: Date
    public let timeZone: TimeZone
    public let units: SiriAnswers.Units

    public init(context: ModelContext, now: Date = .now, timeZone: TimeZone = .current, units: SiriAnswers.Units) {
        self.context = context
        self.now = now
        self.timeZone = timeZone
        self.units = units
    }

    public var today: LoggedDay { LoggedDay(date: now, timeZone: timeZone) }

    // MARK: Logging food

    /// What one spoken item ("two eggs", "a slice of toast") resolved to.
    public enum ItemResolution {
        case food(Food, EntryAmount)
        /// Several foods could be meant; Siri asks which.
        case several([Food])
        /// The food is certain but the amount isn't; Siri asks for it.
        case needsAmount(Food)
        /// Nothing matched. Nothing is logged or estimated.
        case notFound(String)
        /// The item stated its energy ("2 slices of pizza at 260 calories
        /// each"): logged as given, with no food.
        case quickCalories(QuickCalories)
        /// The item stated its energy for several servings without saying
        /// "each" or "in total"; Siri asks which.
        case quickCaloriesBasisUnclear(SpokenQuickCalories.Parsed)
    }

    /// Resolves one spoken item: an item that states its energy is quick
    /// calories and is never matched against foods; any other item is
    /// matched against the user's foods.
    public func resolve(_ phrase: String, amount: String? = nil) throws -> ItemResolution {
        if let parsed = SpokenQuickCalories.parse(phrase) {
            guard let value = parsed.quickCalories() else { return .quickCaloriesBasisUnclear(parsed) }
            return .quickCalories(value)
        }
        let candidates = try Food.spokenCandidates(in: context)
        switch SpokenFoodMatcher.match(food: phrase, amount: amount, candidates: candidates) {
        case .single(let id, let amount):
            guard let food = Food.withID(id, in: context) else { return .notFound(phrase) }
            return .food(food, amount)
        case .needsAmount(let id, _):
            guard let food = Food.withID(id, in: context) else { return .notFound(phrase) }
            return .needsAmount(food)
        case .several(let ids):
            let foods = ids.compactMap { Food.withID($0, in: context) }
            return foods.isEmpty ? .notFound(phrase) : .several(foods)
        case .none:
            return .notFound(phrase)
        }
    }

    /// The amount for a food the user chose from several: the amount said in
    /// the item ("two slices of toast") if it fits the food, otherwise with
    /// none said, the same default the forms use. `nil` means Siri has to
    /// ask.
    public func amount(inItem item: String, for food: Food) -> EntryAmount? {
        let candidate = SpokenFoodCandidate(
            id: food.persistentModelID,
            name: food.name,
            brand: food.brand,
            basis: food.labelBasis,
            servingSizes: food.servingSizes,
            isFavorite: food.isFavorite,
            lastLoggedAt: nil,
            lastAmount: food.lastLoggedAmount
        )
        let spoken = SpokenFoodMatcher.amountPhrase(in: item, for: candidate)
        return SpokenFoodMatcher.amount(spoken, basis: food.labelBasis, servingSizes: food.servingSizes, lastAmount: food.lastLoggedAmount, foodName: food.name)
    }

    /// An amount the user said when Siri asked for one; `nil` if it doesn't
    /// fit the food's label.
    public func amount(answer spoken: String, for food: Food) -> EntryAmount? {
        guard !spoken.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return SpokenFoodMatcher.amount(spoken, basis: food.labelBasis, servingSizes: food.servingSizes, lastAmount: nil, foodName: food.name)
    }

    /// The question Siri asks when an amount is missing or doesn't fit.
    public func amountQuestion(for food: Food) -> String {
        SiriAnswers.askAmount(
            food.name,
            servings: ServingScaler.allServings(basis: food.labelBasis, servings: food.servingSizes),
            canUseGrams: ServingScaler.canScale(.grams(100), basis: food.labelBasis, servings: food.servingSizes),
            canUseMilliliters: ServingScaler.canScale(.milliliters(100), basis: food.labelBasis, servings: food.servingSizes)
        )
    }

    // MARK: Quick calories

    /// The question Siri asks when a quick item's energy could be per
    /// serving or in total.
    public func quickCaloriesBasisQuestion(for parsed: SpokenQuickCalories.Parsed) -> String {
        SiriAnswers.quickCaloriesBasisQuestion(kilocalories: parsed.energyKilocalories, units: units)
    }

    /// The quick calories for the user's answer to that question.
    public func quickCalories(_ parsed: SpokenQuickCalories.Parsed, basis: SpokenQuickCalories.Basis) -> QuickCalories? {
        parsed.quickCalories(resolving: basis)
    }

    /// Typed quick calories, from Shortcuts: `energy` is per serving, no
    /// servings means one. `nil` when the result isn't valid.
    ///
    /// Food energy is what people mean by "calories", so small calories
    /// (`.calories`) read as kilocalories, as `.kilocalories` do: Siri may
    /// hear "260 calories" as either. Every other unit is converted.
    public func quickCalories(energy: Measurement<UnitEnergy>, name: String?, servings: Double?) -> QuickCalories? {
        let kilocalories = switch energy.unit {
        case UnitEnergy.calories, UnitEnergy.kilocalories: energy.value
        default: energy.converted(to: .kilocalories).value
        }
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = QuickCalories(name: trimmed?.isEmpty == false ? trimmed : nil, energyKilocalories: kilocalories, servings: servings ?? 1)
        return value.isValid ? value : nil
    }

    /// Logs quick calories into the meal Siri picks (the day's meal of
    /// that type, or a new one), and says what was logged and what's left.
    @discardableResult
    public func logQuickCalories(_ value: QuickCalories, meal: MealType?, day: LoggedDay?) throws -> (entry: FoodEntry, answer: String) {
        let logged = try log([SpokenLogItem(quickCalories: value)], meal: meal, day: day)
        guard let entry = logged.entries.first else { throw SiriActionError.nothingToLog }
        return (entry, logged.answer)
    }

    /// Logs every item into one meal in one save, and says what was logged
    /// and what's left of today's goal. Quick calories outside the limits
    /// log nothing, foods included.
    @discardableResult
    public func log(_ items: [SpokenLogItem], meal: MealType?, day: LoggedDay?) throws -> (entries: [FoodEntry], answer: String) {
        // Never add an empty meal.
        guard !items.isEmpty else { throw SiriActionError.nothingToLog }
        for item in items {
            if case .quickCalories(let value) = item.content, !value.isValid { throw SiriActionError.invalidQuickCalories }
        }
        let target = try Meal.spokenTarget(meal: meal, day: day, now: now, timeZone: timeZone, in: context)
        let logged = try context.edit(undoManager: nil) {
            try FoodEntry.log(items, into: target, timeZone: timeZone, now: now, in: context)
        }
        let summary = try DaySummary.load(day: target.day, in: context)
        let answer = SiriAnswers.logged(
            items.map(spokenName),
            mealType: logged.meal.mealType,
            dayPhrase: dayPhrase(target.day),
            remaining: summary.remaining,
            units: units
        )
        return (logged.entries, answer)
    }

    // MARK: Logging weight

    @discardableResult
    public func logWeight(kilograms: Double, at date: Date?) -> (weight: WeightEntry, answer: String) {
        let weight = context.edit(undoManager: nil) {
            WeightEntry.log(kilograms: kilograms, at: date ?? now, in: context)
        }
        return (weight, SiriAnswers.loggedWeight(kilograms, units: units))
    }

    // MARK: Changing and deleting

    /// Changes an entry's amount (against its logged snapshot) and, when
    /// given, its meal type or time. A field that wasn't mentioned is `nil`
    /// and left alone.
    ///
    /// Only the time of day is taken from `time`, kept on the meal's own
    /// day: "change yesterday's banana to 8am" stays yesterday. Entries
    /// have no time of their own, so a time alone moves the entry's whole
    /// meal. A new meal type moves just this entry, into that day's meal of
    /// the type (keeping that meal's time) or a new one at `time`.
    public func change(_ entry: FoodEntry, amount spoken: String?, meal mealType: MealType?, time: Date?) throws -> String {
        var newAmount: EntryAmount?
        if let spoken, !spoken.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let amount = SpokenFoodMatcher.changedAmount(spoken, current: entry.amount, basis: entry.snapshotBasis, servingSizes: entry.snapshotServingSizes) else {
                throw SiriActionError.amountDoesntFit(name: entry.name)
            }
            newAmount = amount
        }
        try context.edit(undoManager: nil) {
            if let newAmount {
                try entry.setAmount(newAmount)
            }
            if let meal = entry.meal {
                let mealTime = time.map {
                    PasteRule.timestamp(of: $0, sourceTimeZone: timeZone, onto: meal.loggedDay, timeZone: meal.timeZone)
                }
                if let mealType, mealType != meal.mealType {
                    try move(entry, from: meal, to: mealType, time: mealTime)
                } else if let mealTime {
                    meal.setTimestamp(mealTime)
                }
            }
        }
        switch (newAmount, mealType) {
        case (nil, let mealType?):
            return SiriAnswers.movedEntry(entry.name, mealType: mealType)
        case (_?, let mealType?):
            return SiriAnswers.changedAndMovedEntry(entry.name, amount: entry.amount, mealType: mealType, units: units)
        default:
            return SiriAnswers.changedEntry(entry.name, amount: entry.amount, units: units)
        }
    }

    /// Moves one entry to another meal type on the same day: into that
    /// day's meal of the type, or a new one at that meal's usual time (or
    /// `time`).
    private func move(_ entry: FoodEntry, from meal: Meal, to mealType: MealType, time: Date?) throws {
        let target = try Meal.spokenTarget(meal: mealType, day: meal.loggedDay, now: now, timeZone: meal.timeZone, in: context)
        entry.move(to: target, timestamp: time, timeZone: meal.timeZone, in: context)
    }

    /// Changes an app-origin weight. Health-origin weights are refused.
    public func change(_ weight: WeightEntry, kilograms: Double?, date: Date?) throws -> String {
        guard weight.origin == .app else { throw SiriActionError.healthWeightIsReadOnly(sourceName: weight.healthSourceName) }
        try context.edit(undoManager: nil) {
            try weight.update(kilograms: kilograms, timestamp: date)
        }
        return SiriAnswers.changedWeight(weight.kilograms, units: units)
    }

    /// The question Siri asks before deleting an entry.
    public func deleteQuestion(for entry: FoodEntry) -> String {
        let meal = entry.meal
        return SiriAnswers.confirmDeleteEntry(
            entry.name,
            mealType: meal?.mealType ?? .snack,
            dayPhrase: dayPhrase(meal?.loggedDay ?? LoggedDay(date: entry.createdAt, timeZone: timeZone))
        )
    }

    /// Deletes an entry through `HealthRecords`, so its Health samples are
    /// deleted too. Call only after the user confirmed.
    public func delete(_ entry: FoodEntry) -> String {
        let name = entry.name
        context.edit(undoManager: nil) {
            HealthRecords.delete(entry, in: context)
        }
        return SiriAnswers.deleted(name)
    }

    /// The question Siri asks before deleting a weight; refuses a
    /// Health-origin weight before asking.
    public func deleteQuestion(for weight: WeightEntry) throws -> String {
        guard weight.origin == .app else { throw SiriActionError.healthWeightIsReadOnly(sourceName: weight.healthSourceName) }
        return SiriAnswers.confirmDeleteWeight(weight.kilograms, dayPhrase: dayPhrase(LoggedDay(date: weight.timestamp, timeZone: timeZone)), units: units)
    }

    /// Deletes an app-origin weight through `HealthRecords`. Call only after
    /// the user confirmed.
    public func delete(_ weight: WeightEntry) throws -> String {
        let answer = SiriAnswers.deleted("your weight of \(SiriAnswers.weight(weight.kilograms, units: units))")
        do {
            try context.edit(undoManager: nil) {
                try HealthRecords.delete(weight, in: context)
            }
        } catch HealthRecordError.readOnly {
            throw SiriActionError.healthWeightIsReadOnly(sourceName: weight.healthSourceName)
        }
        return answer
    }

    // MARK: Questions

    public func caloriesLeft(on day: LoggedDay?) throws -> String {
        let day = day ?? today
        let summary = try DaySummary.load(day: day, in: context)
        return SiriAnswers.caloriesLeft(
            dayPhrase: dayPhrase(day),
            eatenKilocalories: summary.eatenKilocalories,
            hasEntries: try hasEntries(on: day),
            remaining: summary.remaining,
            units: units
        )
    }

    public func nutrientTotal(_ nutrient: Nutrient, on day: LoggedDay?) throws -> String {
        let day = day ?? today
        let summary = try DaySummary.load(day: day, in: context)
        return SiriAnswers.nutrientTotal(
            nutrient,
            amount: summary.nutrition.totals[nutrient],
            incomplete: summary.nutrition.incomplete.contains(nutrient),
            hasEntries: try hasEntries(on: day),
            dayPhrase: dayPhrase(day),
            units: units
        )
    }

    public func dayLog(on day: LoggedDay?, meal: MealType?) throws -> String {
        let day = day ?? today
        let meals = try Meal.on(day, in: context).map {
            SiriAnswers.LoggedMeal(mealType: $0.mealType, items: $0.sortedEntries.map(\.name))
        }
        return SiriAnswers.dayLog(meals, meal: meal, dayPhrase: dayPhrase(day))
    }

    public func latestWeight() throws -> String {
        var descriptor = WeightEntry.newestFirst
        descriptor.fetchLimit = 1
        let latest = try context.fetch(descriptor).first
        let phrase = latest.map { dayPhrase(LoggedDay(date: $0.timestamp, timeZone: timeZone)) } ?? ""
        return SiriAnswers.latestWeight(kilograms: latest?.kilograms, datePhrase: phrase, units: units)
    }

    public func weightTrend(over range: TrendRange) throws -> String {
        SiriAnswers.weightChange(try report(range).weight.change, range: range, units: units)
    }

    public func averageCalories(over range: TrendRange) throws -> String {
        SiriAnswers.averageCalories(try report(range).calories.summary, range: range, units: units)
    }

    // MARK: Helpers

    /// How the logged answer names an item: a food by its name, quick
    /// calories with its servings and total ("2 slices of pizza, 520
    /// calories").
    private func spokenName(_ item: SpokenLogItem) -> String {
        switch item.content {
        case .food(let food, _):
            food.name
        case .quickCalories(let value):
            SiriAnswers.quickItem(name: value.name, servings: value.servings, servingName: value.servingName, totalKilocalories: value.totalKilocalories, units: units)
        }
    }

    func report(_ range: TrendRange) throws -> TrendReport {
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        return try TrendLoader.report(range: range, today: today, firstWeekday: calendar.firstWeekday, timeZone: timeZone, in: context)
    }

    func dayPhrase(_ day: LoggedDay) -> String {
        let formatted = day.start(in: timeZone).formatted(.dateTime.weekday(.wide).month(.wide).day().locale(units.locale))
        return SiriAnswers.dayPhrase(day, today: today, formattedDate: formatted)
    }

    private func hasEntries(on day: LoggedDay) throws -> Bool {
        try Meal.on(day, in: context).contains { !($0.entries ?? []).isEmpty }
    }
}
