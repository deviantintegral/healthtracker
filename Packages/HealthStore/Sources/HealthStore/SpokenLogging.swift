import Foundation
import HealthCore
import SwiftData

// Logging by voice (Siri and Shortcuts). The rules live in HealthCore
// (`SpokenFoodMatcher`, `SpokenLogTarget`); these map the models to them and
// make the inserts, so the intents never insert or delete models themselves.
// Like the other helpers, nothing here saves: the caller wraps the call in
// `ModelContext.edit(undoManager:_:)`.

extension SchemaV6.Food {
    /// Every food as the spoken food matcher sees it, with its favourite
    /// flag and, from the latest entries, when it was last logged and how
    /// much.
    public static func spokenCandidates(in context: ModelContext) throws -> [SpokenFoodCandidate<PersistentIdentifier>] {
        let foods = try context.fetch(byName)
        var lastUse: [PersistentIdentifier: (date: Date, amount: EntryAmount)] = [:]
        // Newest first, so the first entry seen for a food is its latest.
        for entry in try context.fetch(FoodEntry.recentHistory) {
            guard let id = entry.food?.persistentModelID, lastUse[id] == nil else { continue }
            lastUse[id] = (entry.createdAt, entry.amount)
        }
        return foods.map { food in
            let use = lastUse[food.persistentModelID]
            return SpokenFoodCandidate(
                id: food.persistentModelID,
                name: food.name,
                brand: food.brand,
                basis: food.labelBasis,
                servingSizes: food.servingSizes,
                isFavorite: food.isFavorite,
                lastLoggedAt: use?.date,
                lastAmount: use?.amount
            )
        }
    }

    /// The food with `id` in `context`, or `nil` if it was deleted.
    public static func withID(_ id: PersistentIdentifier, in context: ModelContext) -> Food? {
        let descriptor = FetchDescriptor<Food>(predicate: #Predicate { $0.persistentModelID == id })
        return try? context.fetch(descriptor).first
    }
}

extension SchemaV6.Meal {
    /// Where a spoken log goes: the day, meal type and time, and the
    /// existing meal of that type on that day to join, if there is one.
    public static func spokenTarget(
        meal mealType: MealType?,
        day: LoggedDay?,
        now: Date = .now,
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) throws -> SpokenLogTarget<PersistentIdentifier> {
        let candidateDay = day ?? LoggedDay(date: now, timeZone: timeZone)
        let meals = try Meal.on(candidateDay, in: context)
        return SpokenLogTarget.make(meal: mealType, day: day, now: now, timeZone: timeZone, existingMeals: meals.map(\.slot))
    }
}

/// One food and amount to log by voice.
public struct SpokenLogItem {
    public let food: Food
    public let amount: EntryAmount

    public init(food: Food, amount: EntryAmount) {
        self.food = food
        self.amount = amount
    }
}

extension SchemaV6.FoodEntry {
    /// Logs every item into the meal `target` names: the existing meal, or
    /// a new one of its type at its time. Each entry snapshots its food. If
    /// any amount doesn't scale against its food, nothing is inserted.
    /// Returns the meal and the new entries, in the items' order.
    @discardableResult
    public static func log(
        _ items: [SpokenLogItem],
        into target: SpokenLogTarget<PersistentIdentifier>,
        timeZone: TimeZone = .current,
        now: Date = .now,
        in context: ModelContext
    ) throws(ScalingError) -> (meal: Meal, entries: [FoodEntry]) {
        // Check every amount before making any entry: `make` links the
        // entry to its food, which inserts it into the food's context, so a
        // failure after the first entry would leave it behind.
        for item in items {
            _ = try ServingScaler.factor(for: item.amount, basis: item.food.labelBasis, servings: item.food.servingSizes)
        }
        var entries: [FoodEntry] = []
        for item in items {
            entries.append(try FoodEntry.make(food: item.food, amount: item.amount))
        }
        let meal: Meal
        switch target.meal {
        case .existing(let id):
            if let existing = Meal.withID(id, in: context) {
                meal = existing
            } else {
                meal = Meal(timestamp: target.timestamp, timeZone: timeZone, mealType: target.mealType)
                context.insert(meal)
            }
        case .newMeal(let type):
            meal = Meal(timestamp: target.timestamp, timeZone: timeZone, mealType: type)
            context.insert(meal)
        }
        for (index, entry) in entries.enumerated() {
            context.insert(entry)
            entry.meal = meal
            // A millisecond apart, so they keep the spoken order.
            entry.createdAt = now.addingTimeInterval(Double(index) / 1000)
        }
        return (meal, entries)
    }

    /// Moves the entry into the meal `target` names: the existing meal, or a
    /// new one of its type at `timestamp` (or the target's time). Bumps the
    /// Health sync version, since Health stores the meal time on the
    /// entry's samples. A meal left empty is deleted.
    public func move(to target: SpokenLogTarget<PersistentIdentifier>, timestamp: Date? = nil, timeZone: TimeZone, in context: ModelContext) {
        let source = meal
        let destination: Meal
        if case .existing(let id) = target.meal, let existing = Meal.withID(id, in: context) {
            destination = existing
        } else {
            destination = Meal(timestamp: timestamp ?? target.timestamp, timeZone: timeZone, mealType: target.mealType)
            context.insert(destination)
        }
        guard destination !== source else { return }
        let sourceEmptied = source.map { ($0.entries ?? []).allSatisfy { $0 === self } } ?? false
        meal = destination
        healthSyncVersion += 1
        if sourceEmptied, let source {
            context.delete(source)
        }
    }

    /// The entry with `id` in `context`, or `nil` if it was deleted.
    public static func withID(_ id: PersistentIdentifier, in context: ModelContext) -> FoodEntry? {
        let descriptor = FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.persistentModelID == id })
        return try? context.fetch(descriptor).first
    }
}

extension SchemaV6.WeightEntry {
    /// Logs an app-origin weight, which the next Health sync writes to
    /// Apple Health.
    @discardableResult
    public static func log(kilograms: Double, at timestamp: Date = .now, in context: ModelContext) -> WeightEntry {
        let entry = WeightEntry(timestamp: timestamp, kilograms: kilograms)
        context.insert(entry)
        return entry
    }

    /// The weight with `id` in `context`, or `nil` if it was deleted.
    public static func withID(_ id: PersistentIdentifier, in context: ModelContext) -> WeightEntry? {
        let descriptor = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.persistentModelID == id })
        return try? context.fetch(descriptor).first
    }
}
