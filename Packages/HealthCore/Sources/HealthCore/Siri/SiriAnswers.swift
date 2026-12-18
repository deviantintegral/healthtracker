import Foundation

/// The words Siri speaks (and shows) in answer to questions about the log,
/// built from plain values. Numbers are rounded the way the app shows them:
/// energy to whole kcal or kJ, weight to one decimal in kg or lb, other
/// nutrients to at most one decimal.
///
/// Day phrases are "today", "yesterday" or "on <date>" (see `dayPhrase`).
/// Answers about a day other than today are worded in the past tense.
public enum SiriAnswers {
    public enum WeightUnit: String, Codable, Sendable, CaseIterable {
        case kilograms
        case pounds
    }

    public struct Units: Hashable, Sendable {
        public var energy: EnergyUnit
        public var weight: WeightUnit
        public var locale: Locale

        public init(energy: EnergyUnit, weight: WeightUnit, locale: Locale) {
            self.energy = energy
            self.weight = weight
            self.locale = locale
        }
    }

    // MARK: Numbers

    /// An energy in the user's unit, for example "1,850 kcal".
    public static func energy(_ kilocalories: Double, units: Units) -> String {
        "\(number(units.energy.value(fromKilocalories: kilocalories), fractionLength: 0...0, units: units)) \(units.energy.rawValue)"
    }

    /// An energy in the user's unit with the unit in words, for spoken
    /// sentences: "1,850 calories" or "7,740 kilojoules" (rule 13 in
    /// `docs/ui-text.md`: Siri reads it aloud, so no "kcal" or "kJ").
    /// `energy` keeps the symbol for places that only show it.
    public static func spokenEnergy(_ kilocalories: Double, units: Units) -> String {
        let value = roundedDisplayEnergy(kilocalories, units: units)
        let one = abs(value) == 1
        let unit = switch units.energy {
        case .kilocalories: one ? "calorie" : "calories"
        case .kilojoules: one ? "kilojoule" : "kilojoules"
        }
        return "\(number(value, fractionLength: 0...0, units: units)) \(unit)"
    }

    /// A weight in the user's unit, for example "82.4 kg" or "181.7 lb".
    public static func weight(_ kilograms: Double, units: Units) -> String {
        "\(number(weightValue(kilograms, units: units), fractionLength: 1...1, units: units)) \(weightSymbol(units))"
    }

    // MARK: Phrases

    /// "today", "yesterday" or "on <formattedDate>".
    public static func dayPhrase(_ day: LoggedDay, today: LoggedDay, formattedDate: String) -> String {
        if day == today { return "today" }
        if day == today.adding(days: -1) { return "yesterday" }
        return "on \(formattedDate)"
    }

    public static func rangePhrase(_ range: TrendRange) -> String {
        switch range {
        case .week: "the past week"
        case .month: "the past 30 days"
        case .sixMonths: "the past 6 months"
        case .year: "the past year"
        case .all: "your whole history"
        }
    }

    // MARK: Today

    /// Calories left or over the goal, with "no goal set" and "nothing
    /// logged" wordings.
    public static func caloriesLeft(dayPhrase: String, eatenKilocalories: Double, hasEntries: Bool, remaining: RemainingCalories, units: Units) -> String {
        let today = isToday(dayPhrase)
        let setGoal = "Set a calorie goal in Settings to see what’s left."
        switch remaining {
        case .noGoal:
            guard hasEntries else { return "\(nothingLogged(dayPhrase)) \(setGoal)" }
            return "\(today ? "You’ve eaten" : "You ate") \(spokenEnergy(eatenKilocalories, units: units)) \(dayPhrase). \(setGoal)"
        case .kilocalories(let left):
            let isOver = roundedDisplayEnergy(left, units: units) < 0
            let amount = spokenEnergy(abs(left), units: units)
            if !hasEntries {
                let rest = isOver
                    ? "\(today ? "You’re" : "You were") \(amount) over your goal."
                    : "\(today ? "You have" : "You had") \(amount) left."
                return "\(nothingLogged(dayPhrase)) \(rest)"
            }
            return isOver
                ? "\(today ? "You’re" : "You were") \(amount) over your goal \(dayPhrase)."
                : "\(today ? "You have" : "You had") \(amount) left \(dayPhrase)."
        }
    }

    /// A nutrient's total for a day. `amount` is `nil` when none of the
    /// day's foods list the nutrient; `hasEntries` is false when nothing was
    /// logged at all. An incomplete total is a lower bound ("at least").
    public static func nutrientTotal(_ nutrient: Nutrient, amount: Double?, incomplete: Bool, hasEntries: Bool = true, dayPhrase: String, units: Units) -> String {
        guard hasEntries else { return nothingLogged(dayPhrase) }
        let name = spokenName(nutrient)
        guard let amount else {
            let foods = dayPhrase.hasPrefix("on ") ? "the foods \(dayPhrase)" : "\(dayPhrase)’s foods"
            return "None of \(foods) list \(name)."
        }
        let value = nutrient == .energy
            ? spokenEnergy(amount, units: units)
            : "\(number(amount, fractionLength: 0...1, units: units)) \(nutrient.unit.rawValue)"
        let had = isToday(dayPhrase) ? "You’ve had" : "You had"
        guard incomplete else { return "\(had) \(value) of \(name) \(dayPhrase)." }
        return "\(had) at least \(value) of \(name) \(dayPhrase). Some foods don’t list it."
    }

    /// One meal's entries, by name.
    public struct LoggedMeal: Hashable, Sendable {
        public var mealType: MealType
        public var items: [String]

        public init(mealType: MealType, items: [String]) {
            self.mealType = mealType
            self.items = items
        }
    }

    /// A day's entries grouped by meal, in `MealType.allCases` order, or
    /// only `meal`'s when given. Several meals of one type are combined.
    public static func dayLog(_ meals: [LoggedMeal], meal: MealType?, dayPhrase: String) -> String {
        let clauses: [String] = MealType.allCases.compactMap { type in
            guard meal == nil || meal == type else { return nil }
            let items = meals.filter { $0.mealType == type }.flatMap(\.items)
            guard !items.isEmpty else { return nil }
            return "\(list(items)) \(type == .snack ? "as a snack" : "for \(type.name.lowercased())")"
        }
        guard !clauses.isEmpty else {
            let what = switch meal {
            case nil: "anything"
            case .snack: "a snack"
            case let meal?: meal.name.lowercased()
            }
            return "You didn’t log \(what) \(dayPhrase)."
        }
        let joined = clauses.count == 1
            ? clauses[0]
            : clauses.dropLast().joined(separator: ", ") + ", and " + clauses.last!
        return "\(capitalized(dayPhrase)) you had \(joined)."
    }

    // MARK: Weight

    /// The latest weight, for example "Your latest weight is 82.4 kg, from today."
    public static func latestWeight(kilograms: Double?, datePhrase: String, units: Units) -> String {
        guard let kilograms else { return "You haven’t logged a weight yet." }
        return "Your latest weight is \(weight(kilograms, units: units)), from \(datePhrase)."
    }

    /// The weight trend's change over a range, "steady" when it rounds to
    /// zero in the user's unit.
    public static func weightChange(_ kilograms: Double?, range: TrendRange, units: Units) -> String {
        let over = rangePhrase(range)
        guard let kilograms else { return "There aren’t enough weigh-ins in \(over) to show a trend." }
        let rounded = (weightValue(kilograms, units: units) * 10).rounded() / 10
        guard rounded != 0 else { return "Your weight trend is steady over \(over)." }
        return "Your weight trend is \(rounded < 0 ? "down" : "up") \(weight(abs(kilograms), units: units)) over \(over)."
    }

    // MARK: Trends

    /// Average calories a day over a range, with the days on budget when
    /// any day had a goal.
    public static func averageCalories(_ summary: CalorieSummary, range: TrendRange, units: Units) -> String {
        let over = rangePhrase(range)
        guard let average = summary.averageEatenKilocalories else {
            return "You haven’t logged enough over \(over) to show an average."
        }
        let head = "Over \(over) you averaged \(spokenEnergy(average, units: units)) a day"
        guard summary.daysWithBudget > 0 else { return head + "." }
        let days = summary.daysWithBudget == 1 ? "day" : "days"
        return head + ", and stayed within your budget on \(summary.daysOnBudget) of \(summary.daysWithBudget) \(days)."
    }

    // MARK: Changes made by voice

    /// An amount as Siri reads it: "1 medium (118 g)", "2 × 1 slice (35 g)",
    /// "150 g" or "250 ml".
    public static func amount(_ amount: EntryAmount, units: Units) -> String {
        switch amount {
        case .servings(let count, let name):
            count == 1 ? name : "\(number(count, fractionLength: 0...2, units: units)) × \(name)"
        case .grams(let grams):
            "\(number(grams, fractionLength: 0...1, units: units)) g"
        case .milliliters(let ml):
            "\(number(ml, fractionLength: 0...1, units: units)) ml"
        }
    }

    /// What a spoken log added, and what's left of today's goal when the
    /// log was for today and there is one: "Logged Banana and Toast for
    /// breakfast today. You have 1,250 calories left."
    public static func logged(_ items: [String], mealType: MealType, dayPhrase: String, remaining: RemainingCalories, units: Units) -> String {
        let meal = mealType == .snack ? "as a snack" : "for \(mealType.name.lowercased())"
        let head = "Logged \(list(items)) \(meal) \(dayPhrase)."
        guard isToday(dayPhrase), case .kilocalories(let left) = remaining else { return head }
        let rest = roundedDisplayEnergy(left, units: units) < 0
            ? "You’re \(spokenEnergy(abs(left), units: units)) over your goal."
            : "You have \(spokenEnergy(left, units: units)) left."
        return "\(head) \(rest)"
    }

    /// The question when a spoken quick item with several servings doesn't
    /// say whether its energy is per serving or in total: "Is that 260
    /// calories each, or in total?"
    public static func quickCaloriesBasisQuestion(kilocalories: Double, units: Units) -> String {
        "Is that \(spokenEnergy(kilocalories, units: units)) each, or in total?"
    }

    /// A logged quick item, with the total: "2 slices of pizza, 520
    /// calories", "pizza, 300 calories" for one serving, "300 calories"
    /// with no name. `name` is the entry's name, or `nil` for the default.
    public static func quickItem(name: String?, servings: Double, servingName: String, totalKilocalories: Double, units: Units) -> String {
        let energy = spokenEnergy(totalKilocalories, units: units)
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let food = trimmed.isEmpty || trimmed == QuickCalories.defaultName ? nil : lowercasingPlainFirstLetter(trimmed)
        if servings == 1 {
            return food.map { "\($0), \(energy)" } ?? energy
        }
        let count = number(servings, fractionLength: 0...2, units: units)
        let unit = pluralized(servingName)
        return "\(count) \(food.map { "\(unit) of \($0)" } ?? unit), \(energy)"
    }

    /// "Logged 82.4 kg."
    public static func loggedWeight(_ kilograms: Double, units: Units) -> String {
        "Logged \(weight(kilograms, units: units))."
    }

    /// "Changed Banana to 2 × 1 medium (118 g)."
    public static func changedEntry(_ name: String, amount: EntryAmount, units: Units) -> String {
        "Changed \(name) to \(self.amount(amount, units: units))."
    }

    /// "Changed Banana to 2 × 1 medium (118 g) and moved it to lunch." for
    /// a change of amount and meal together.
    public static func changedAndMovedEntry(_ name: String, amount: EntryAmount, mealType: MealType, units: Units) -> String {
        "Changed \(name) to \(self.amount(amount, units: units)) and moved it to \(mealPhrase(mealType))."
    }

    /// "Moved Banana to lunch." for a change of meal or time only.
    public static func movedEntry(_ name: String, mealType: MealType) -> String {
        "Moved \(name) to \(mealPhrase(mealType))."
    }

    private static func mealPhrase(_ mealType: MealType) -> String {
        mealType == .snack ? "a snack" : mealType.name.lowercased()
    }

    /// Said when the app opens New Food for a food Siri couldn't find.
    public static func openedNewFood(_ name: String) -> String {
        "Add \(name) in New Food, then log it."
    }

    /// "Changed your weight to 82.4 kg."
    public static func changedWeight(_ kilograms: Double, units: Units) -> String {
        "Changed your weight to \(weight(kilograms, units: units))."
    }

    /// The question before a deletion: "Delete Banana from breakfast
    /// today?"
    public static func confirmDeleteEntry(_ name: String, mealType: MealType, dayPhrase: String) -> String {
        "Delete \(name) from \(mealType == .snack ? "your snack" : mealType.name.lowercased()) \(dayPhrase)?"
    }

    /// "Delete your weight of 82.4 kg from today?"
    public static func confirmDeleteWeight(_ kilograms: Double, dayPhrase: String, units: Units) -> String {
        "Delete your weight of \(weight(kilograms, units: units)) from \(dayPhrase)?"
    }

    /// "Deleted Banana."
    public static func deleted(_ name: String) -> String {
        "Deleted \(name)."
    }

    /// A spoken food that matched none of the user's foods. Nothing is
    /// estimated: Siri offers to open New Food with the name filled in.
    public static func foodNotFound(_ name: String) -> String {
        "I couldn’t find \(name) in your foods, so I didn’t log anything. Do you want to add it?"
    }

    /// The question when the food is known but the amount isn't: "How much
    /// Banana? For example 1 medium (118 g) or 100 g."
    public static func askAmount(_ name: String, servings: [ServingSize], canUseGrams: Bool, canUseMilliliters: Bool) -> String {
        var examples = servings.prefix(2).map(\.name)
        if canUseGrams { examples.append("100 g") } else if canUseMilliliters { examples.append("250 ml") }
        guard !examples.isEmpty else { return "How much \(name)?" }
        let joined = examples.count == 1 ? examples[0] : examples.dropLast().joined(separator: ", ") + " or " + examples.last!
        return "How much \(name)? For example \(joined)."
    }

    /// A spoken amount the food's label can't take.
    public static func amountDoesntFit(_ name: String) -> String {
        "That amount doesn’t fit \(name)’s label, so I didn’t change anything."
    }

    /// Weights imported from Apple Health are read-only in the app.
    public static func healthWeightIsReadOnly(sourceName: String?) -> String {
        "That weight is from \(sourceName ?? "Apple Health"). Change or delete it in the Health app."
    }

    // MARK: Helpers

    private static let poundsPerKilogram = 1 / 0.45359237

    private static func weightValue(_ kilograms: Double, units: Units) -> Double {
        switch units.weight {
        case .kilograms: kilograms
        case .pounds: kilograms * poundsPerKilogram
        }
    }

    private static func weightSymbol(_ units: Units) -> String {
        switch units.weight {
        case .kilograms: "kg"
        case .pounds: "lb"
        }
    }

    /// "Pizza" is spoken "pizza", but "KFC burger" and "McDonald's" keep
    /// their capitals.
    private static func lowercasingPlainFirstLetter(_ phrase: String) -> String {
        let first = phrase.prefix { !$0.isWhitespace }
        guard first.dropFirst().allSatisfy({ !$0.isUppercase }) else { return phrase }
        return phrase.prefix(1).lowercased() + phrase.dropFirst()
    }

    /// "slice" is "slices"; only the last word changes.
    static func pluralized(_ phrase: String) -> String {
        guard let last = phrase.last else { return phrase }
        if phrase.hasSuffix("s") || ["ch", "sh", "x", "z"].contains(where: phrase.hasSuffix) { return phrase + "es" }
        if last == "y", phrase.count > 1, !"aeiou".contains(phrase[phrase.index(before: phrase.index(before: phrase.endIndex))]) {
            return phrase.dropLast() + "ies"
        }
        return phrase + "s"
    }

    private static func roundedDisplayEnergy(_ kilocalories: Double, units: Units) -> Double {
        units.energy.value(fromKilocalories: kilocalories).rounded()
    }

    private static func number(_ value: Double, fractionLength: ClosedRange<Int>, units: Units) -> String {
        // Negative zero would format as "-0".
        let value = value == 0 ? 0 : value
        return value.formatted(.number.precision(.fractionLength(fractionLength)).locale(units.locale))
    }

    private static func isToday(_ dayPhrase: String) -> Bool {
        dayPhrase == "today"
    }

    private static func nothingLogged(_ dayPhrase: String) -> String {
        isToday(dayPhrase) ? "You haven’t logged anything today." : "You didn’t log anything \(dayPhrase)."
    }

    /// Lower-cased, except names that keep their capitals ("Vitamin C").
    private static func spokenName(_ nutrient: Nutrient) -> String {
        switch nutrient {
        case .vitaminA, .vitaminC, .vitaminD: nutrient.name
        default: nutrient.name.lowercased()
        }
    }

    /// "A", "A and B", "A, B and C".
    private static func list(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items.last!
    }

    private static func capitalized(_ phrase: String) -> String {
        phrase.prefix(1).uppercased() + phrase.dropFirst()
    }
}
