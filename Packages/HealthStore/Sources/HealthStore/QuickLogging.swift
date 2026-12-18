import Foundation
import HealthCore
import SwiftData

// Quick logging: recent and favourite foods, re-logging an entry, Log Again,
// and pasting or moving entries into a meal. The rules live in HealthCore;
// these map the models to them. Re-logged and pasted entries are made only by `FoodEntry.relog`, so
// the snapshot rule stays in one place.

/// A recently logged food and the amount logged last time.
public struct RecentFoodRecord: Identifiable {
    public let food: Food
    public let lastAmount: EntryAmount

    public var id: PersistentIdentifier { food.persistentModelID }
}

extension FoodEntry {
    /// How many of the latest entries the recents ranking looks at. Enough
    /// for normal use without scanning years of history.
    public static let recentHistoryLimit = 200

    /// The latest entries by creation time, for `Food.recents(from:)`.
    public static var recentHistory: FetchDescriptor<FoodEntry> {
        var descriptor = FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = recentHistoryLimit
        return descriptor
    }

    /// The entry as the recents ranking sees it.
    var loggedFoodUse: LoggedFoodUse<PersistentIdentifier> {
        LoggedFoodUse(foodID: food?.persistentModelID, key: syncID.uuidString, loggedAt: createdAt, amount: amount)
    }

    /// A new, unattached entry repeating `source`'s amount. It snapshots the
    /// food's current label when the food still exists and the amount
    /// scales against it, and otherwise copies `source`'s snapshot (keeping
    /// the food link if the food exists). Identity and Health sync fields
    /// are new, never copied; a quick calories entry stays one. The caller
    /// inserts it and sets its meal.
    public static func relog(_ source: FoodEntry, createdAt: Date = .now) -> FoodEntry {
        let food = source.food
        let currentLabel = food.map { FoodLabelScale(basis: $0.labelBasis, servingSizes: $0.servingSizes) }
        let entry: FoodEntry
        if let food, RelogRule.source(amount: source.amount, currentLabel: currentLabel) == .currentLabel,
           let fresh = try? FoodEntry.make(food: food, amount: source.amount) {
            entry = fresh
        } else {
            entry = FoodEntry(
                name: source.name,
                brand: source.brand,
                basis: source.snapshotBasis,
                servingSizes: source.snapshotServingSizes,
                labelNutrients: source.labelNutrients,
                incompleteNutrients: source.incompleteNutrients,
                amount: source.amount
            )
            entry.food = food
            // A quick calories entry has no food, so it always lands here,
            // and stays editable as one.
            entry.isQuickCalories = source.isQuickCalories
        }
        entry.createdAt = createdAt
        return entry
    }

    /// Logs `amount` of `food` into `meal` while it's still stored, else
    /// into a new meal of `mealType` at `timestamp` (Add Food's empty meal,
    /// or the meal an earlier log in the same dialog made, which Undo may
    /// have deleted). Returns the entry; its `meal` is the meal used.
    ///
    /// Throws, inserting nothing, when the amount doesn't scale against the
    /// food's label. The caller wraps it in `ModelContext.edit(undoManager:)`
    /// with anything that goes with it (copying a reference food), so one
    /// Undo removes the entry and a meal made for it. Add Food logs only
    /// through this, from its amount screen and its quick-log buttons.
    @discardableResult
    public static func log(
        _ food: Food,
        amount: EntryAmount,
        into meal: Meal?,
        orNewMealOf mealType: MealType,
        at timestamp: Date,
        timeZone: TimeZone = .current,
        note: String? = nil,
        in context: ModelContext
    ) throws(ScalingError) -> FoodEntry {
        // Checked first: `make` links the entry to the food, which inserts
        // it into the food's context.
        _ = try ServingScaler.factor(for: amount, basis: food.labelBasis, servings: food.servingSizes)
        let entry = try FoodEntry.make(food: food, amount: amount)
        let target: Meal
        if let meal, let stored = Meal.withID(meal.persistentModelID, in: context) {
            target = stored
        } else {
            target = Meal(timestamp: timestamp, timeZone: timeZone, mealType: mealType, note: note)
            context.insert(target)
        }
        context.insert(entry)
        entry.meal = target
        return entry
    }

    /// Logs `entries` again on today: each goes to today's meal of its
    /// meal's type (its own meal if already on today), creating a meal only
    /// when there is none. Returns the meals that received entries, in the
    /// order first used.
    @discardableResult
    public static func logAgain(_ entries: [FoodEntry], now: Date = .now, timeZone: TimeZone = .current, in context: ModelContext) throws -> [Meal] {
        let today = LoggedDay(date: now, timeZone: timeZone)
        var todaysMeals = try Meal.on(today, in: context)
        var targets: [Meal] = []
        for (index, source) in entries.enumerated() {
            guard let sourceMeal = source.meal else { continue }
            let target: Meal
            switch LogAgainRule.target(forEntryIn: sourceMeal.slot, today: today, todaysMeals: todaysMeals.map(\.slot)) {
            case .existing(let id):
                guard let meal = todaysMeals.first(where: { $0.persistentModelID == id }) ?? (sourceMeal.persistentModelID == id ? sourceMeal : nil) else { continue }
                target = meal
            case .newMeal(let type):
                target = Meal(timestamp: now, timeZone: timeZone, mealType: type)
                context.insert(target)
                todaysMeals.append(target)
            }
            let entry = relog(source, createdAt: now.addingTimeInterval(Double(index) / 1000))
            context.insert(entry)
            entry.meal = target
            if !targets.contains(where: { $0 === target }) {
                targets.append(target)
            }
        }
        return targets
    }
}

extension Food {
    /// Favourite foods by name.
    public static var favorites: FetchDescriptor<Food> {
        FetchDescriptor<Food>(
            predicate: #Predicate { $0.isFavorite },
            sortBy: [SortDescriptor(\.name, comparator: .localizedStandard)]
        )
    }

    /// Distinct foods from `entries` (fetched with
    /// `FoodEntry.recentHistory`), most recently logged first, with the
    /// amount logged last time.
    public static func recents(from entries: [FoodEntry], limit: Int = RecentFoods.defaultLimit) -> [RecentFoodRecord] {
        let foods = Dictionary(entries.compactMap(\.food).map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        return RecentFoods.rank(entries.map(\.loggedFoodUse), limit: limit).compactMap { recent in
            foods[recent.foodID].map { RecentFoodRecord(food: $0, lastAmount: recent.lastAmount) }
        }
    }

    /// The foods of `foods` (in `Food.byName`'s order) matching a search,
    /// best first (`OwnFoodSearch.rank`): the closest names, then
    /// favourites, then the most recently logged in `history` (fetched
    /// with `FoodEntry.recentHistory`).
    public static func search(_ foods: [Food], for text: String, history: [FoodEntry]) -> [Food] {
        let byID = Dictionary(foods.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        let ranked = OwnFoodSearch.rank(
            foods.map { SearchedFood(id: $0.persistentModelID, name: $0.name, brand: $0.brand, isFavorite: $0.isFavorite) },
            matching: text,
            recents: RecentFoods.rank(history.map(\.loggedFoodUse), limit: .max).map(\.foodID)
        )
        return ranked.compactMap { byID[$0] }
    }

    /// Recent foods, read from the latest entries.
    public static func recents(in context: ModelContext, limit: Int = RecentFoods.defaultLimit) throws -> [RecentFoodRecord] {
        recents(from: try context.fetch(FoodEntry.recentHistory), limit: limit)
    }

    /// The amount of this food's most recently logged entry, if any.
    public var lastLoggedAmount: EntryAmount? {
        RecentFoods.lastAmount(in: (entries ?? []).map(\.loggedFoodUse))
    }

    /// The amount to start the amount screen with (`AmountRules`): the last
    /// amount, in the unit it was logged in, if it still scales against
    /// this food's label; otherwise one of the label's serving, 100 ml for
    /// a drink, 100 g or 100 ml, or one of a named size. `nil` only when
    /// nothing can be logged.
    public var suggestedAmount: EntryAmount? {
        AmountPrefill.initialAmount(lastAmount: lastLoggedAmount, basis: labelBasis, servingSizes: servingSizes, foodName: name)
    }
}

extension Meal {
    /// The meal as the Log Again rules see it.
    var slot: MealSlot<PersistentIdentifier> {
        MealSlot(id: persistentModelID, mealType: mealType, timestamp: timestamp, day: loggedDay)
    }

    /// Whether the whole meal can be logged again (it isn't on today).
    public func canLogAgain(now: Date = .now, timeZone: TimeZone = .current) -> Bool {
        LogAgainRule.canLogMealAgain(slot, today: LoggedDay(date: now, timeZone: timeZone))
    }

    /// Logs every entry of this meal again on today, in today's meal of the
    /// same type, creating it if needed. Returns that meal, or `nil` (doing
    /// nothing) if this meal is on today.
    @discardableResult
    public func logAgain(now: Date = .now, timeZone: TimeZone = .current, in context: ModelContext) throws -> Meal? {
        guard canLogAgain(now: now, timeZone: timeZone) else { return nil }
        let today = LoggedDay(date: now, timeZone: timeZone)
        let todaysMeals = try Meal.on(today, in: context)
        let target: Meal
        switch LogAgainRule.target(forMeal: slot, today: today, todaysMeals: todaysMeals.map(\.slot)) {
        case .existing(let id):
            guard let meal = todaysMeals.first(where: { $0.persistentModelID == id }) else { return nil }
            target = meal
        case .newMeal(let type):
            target = Meal(timestamp: now, timeZone: timeZone, mealType: type)
            context.insert(target)
        case nil:
            return nil
        }
        relogEntries(into: target, now: now, in: context)
        return target
    }

    /// Today's meal of `type` that a new food goes into (the latest of
    /// today's meals of that type), or `nil` when a new meal is needed.
    public static func todaysMeal(ofType type: MealType, now: Date = .now, timeZone: TimeZone = .current, in context: ModelContext) throws -> Meal? {
        let today = LoggedDay(date: now, timeZone: timeZone)
        let todaysMeals = try Meal.on(today, in: context)
        switch LogAgainRule.target(forMealType: type, today: today, todaysMeals: todaysMeals.map(\.slot)) {
        case .existing(let id):
            return todaysMeals.first { $0.persistentModelID == id }
        case .newMeal:
            return nil
        }
    }

    /// Pastes copies of `sources` into this meal, after its entries, in
    /// their order. Each is re-logged by `FoodEntry.relog` (the food's
    /// current label, else the old snapshot) with new identity and Health
    /// sync fields. The meal keeps its type, time and note. Returns the new
    /// entries.
    @discardableResult
    public func paste(_ sources: [FoodEntry], now: Date = .now, in context: ModelContext) -> [FoodEntry] {
        Self.relog(sources, into: self, now: now, in: context)
    }

    /// Moves `entries` into this meal. They stay the same entries, keeping
    /// their snapshot and logged time (`createdAt`, which Recents and Siri
    /// read as "last logged"), so they sort among this meal's entries by
    /// when they were first logged. Each moved entry's Health sync version
    /// is bumped, since Health stores the meal time on its samples. Entries
    /// already in this meal stay put, and a source meal left empty is
    /// deleted.
    public func moveIn(_ entries: [FoodEntry], in context: ModelContext) {
        FoodEntry.move(entries, into: self, in: context)
    }

    /// Inserts a new meal for pasted or moved foods (the Log's empty meal
    /// they're pasted into) and pastes or moves `entries` into it, so the
    /// meal is never stored empty. Returns `nil`, inserting nothing, when
    /// there are no entries.
    @discardableResult
    public static func paste(
        _ entries: [FoodEntry],
        moving: Bool,
        intoNewMealAt timestamp: Date,
        timeZone: TimeZone = .current,
        mealType: MealType,
        note: String? = nil,
        now: Date = .now,
        in context: ModelContext
    ) -> Meal? {
        guard !entries.isEmpty else { return nil }
        let meal = Meal(timestamp: timestamp, timeZone: timeZone, mealType: mealType, note: note)
        context.insert(meal)
        if moving {
            meal.moveIn(entries, in: context)
        } else {
            meal.paste(entries, now: now, in: context)
        }
        return meal
    }

    /// The meal with `id` in `context`, or `nil` if it was deleted. Resolves
    /// an identifier copied in another window.
    public static func withID(_ id: PersistentIdentifier, in context: ModelContext) -> Meal? {
        let descriptor = FetchDescriptor<Meal>(predicate: #Predicate { $0.persistentModelID == id })
        return try? context.fetch(descriptor).first
    }

    /// The entries pasting `content` uses now, in order: the copied meal's
    /// foods, or the copied or cut foods still logged. Follows a meal or
    /// food that undo re-created after it was deleted. Empty when nothing
    /// is left, which disables Paste.
    @MainActor
    public static func entriesToPaste(_ content: LogClipboardContent<PersistentIdentifier>, in context: ModelContext) -> [FoodEntry] {
        var resolved: [PersistentIdentifier: FoodEntry] = [:]
        let ids = content.entriesToPaste(
            mealEntries: { id in
                guard let meal = context.liveModel(id, as: Meal.self) else { return nil }
                return meal.sortedEntries.map { entry in
                    resolved[entry.persistentModelID] = entry
                    return entry.persistentModelID
                }
            },
            exists: { id in
                guard let entry = context.liveModel(id, as: FoodEntry.self), entry.meal != nil else { return false }
                resolved[id] = entry
                return true
            }
        )
        return ids.compactMap { resolved[$0] }
    }

    /// Re-logs this meal's entries into `target`, keeping their order.
    private func relogEntries(into target: Meal, now: Date, in context: ModelContext) {
        Self.relog(sortedEntries, into: target, now: now, in: context)
    }

    /// Re-logs `sources` into `target`, a millisecond apart from `now` so
    /// they keep their order after the meal's existing entries.
    @discardableResult
    private static func relog(_ sources: [FoodEntry], into target: Meal, now: Date, in context: ModelContext) -> [FoodEntry] {
        sources.enumerated().map { index, source in
            let entry = FoodEntry.relog(source, createdAt: now.addingTimeInterval(Double(index) / 1000))
            context.insert(entry)
            entry.meal = target
            return entry
        }
    }
}

/// An unsaved meal in the Log's window (added with + or changed with Edit
/// Meal…), as the logged-food editor hands it to `FoodEntry.move`: the
/// time and note the stored meal gets when a moved food fills it.
public struct UnsavedMealValues: Equatable, Sendable {
    public let time: Date
    public let note: String?

    public init(time: Date, note: String? = nil) {
        self.time = time
        self.note = note
    }
}

/// What `FoodEntry.move(_:toDay:mealType:filling:…)` did.
public struct EntryMove {
    /// The entry's meal afterwards.
    public let meal: Meal?
    /// Whether the unsaved meal was stored with the entry, so the Log
    /// stops showing it as unsaved.
    public let filledUnsavedMeal: Bool
}

extension FoodEntry {
    /// Moves `entry` to the meal of `type` on `day`, for the logged-food
    /// editor's Meal and Date fields. HealthCore's `MealDestinationRule`
    /// picks the meal: none when type and day are unchanged; else the
    /// day's latest meal of that type (`moveIn`); else a new meal stored
    /// together with the entry (`paste(_:moving:intoNewMealAt:…)`), so no
    /// empty meal is ever stored. Built on `FoodEntry.move`, so the entry
    /// keeps `createdAt`, its Health sync version is bumped and an emptied
    /// source meal is deleted. Returns the entry's meal afterwards. Callers
    /// wrap it in `ModelContext.edit(undoManager:_:)`.
    @discardableResult
    public static func move(
        _ entry: FoodEntry,
        toDay day: LoggedDay,
        mealType type: MealType,
        now: Date = .now,
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) throws -> Meal? {
        try move(entry, toDay: day, mealType: type, filling: nil, now: now, timeZone: timeZone, in: context).meal
    }

    /// The same move from a Log window that shows `unsaved`, an unsaved
    /// meal of `type` on `day` (the first, `EmptyMeals.unsavedMeal`): when
    /// the day has no saved meal of that type, the new meal is that one,
    /// with its time and note, as Move To fills it (issue #354). The
    /// caller then drops it from the window's unsaved meals.
    @discardableResult
    public static func move(
        _ entry: FoodEntry,
        toDay day: LoggedDay,
        mealType type: MealType,
        filling unsaved: UnsavedMealValues?,
        now: Date = .now,
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) throws -> EntryMove {
        guard let source = entry.meal else { return EntryMove(meal: nil, filledUnsavedMeal: false) }
        let dayMeals = try Meal.on(day, in: context)
        let destination = MealDestinationRule.destination(
            type: type,
            day: day,
            dayMeals: dayMeals.map { (id: $0.persistentModelID, type: $0.mealType, time: $0.timestamp) },
            sourceType: source.mealType,
            sourceTime: source.timestamp,
            sourceTimeZone: source.timeZone,
            sourceDay: source.loggedDay,
            unsavedMealTime: unsaved?.time,
            now: now,
            timeZone: timeZone
        )
        switch destination {
        case .unchanged:
            return EntryMove(meal: source, filledUnsavedMeal: false)
        case .existing(let id):
            guard let meal = dayMeals.first(where: { $0.persistentModelID == id }) else {
                return EntryMove(meal: source, filledUnsavedMeal: false)
            }
            meal.moveIn([entry], in: context)
            return EntryMove(meal: meal, filledUnsavedMeal: false)
        case .newMeal(let timestamp):
            let meal = Meal.paste(
                [entry], moving: true, intoNewMealAt: timestamp, timeZone: timeZone,
                mealType: type, note: unsaved?.note, now: now, in: context
            )
            return EntryMove(meal: meal, filledUnsavedMeal: unsaved != nil && meal != nil)
        }
    }
}
