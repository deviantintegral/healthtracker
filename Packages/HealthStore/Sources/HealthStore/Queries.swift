import Foundation
import HealthCore
import SwiftData

/// A day can start anywhere from UTC−12 to UTC+14, so records "on" a logged
/// day fall inside that day's UTC bounds widened by 14 hours each side.
/// Queries fetch that window and then filter by each record's own zone.
enum DayWindow {
    static let slack: TimeInterval = 14 * 3600

    static func bounds(for day: LoggedDay) -> (start: Date, end: Date) {
        let utc = TimeZone(identifier: "UTC")!
        return (day.start(in: utc).addingTimeInterval(-slack), day.adding(days: 1).start(in: utc).addingTimeInterval(slack))
    }

    /// Bounds covering every day from `first` through `last`.
    static func bounds(from first: LoggedDay, through last: LoggedDay) -> (start: Date, end: Date) {
        (bounds(for: first).start, bounds(for: last).end)
    }
}

extension Meal {
    /// Meals that may be on `day`, oldest first. Narrow the result with
    /// `on(_:)`; a predicate can't evaluate each meal's own time zone.
    public static func candidates(for day: LoggedDay) -> FetchDescriptor<Meal> {
        let (start, end) = DayWindow.bounds(for: day)
        return FetchDescriptor<Meal>(
            predicate: #Predicate { $0.timestamp >= start && $0.timestamp < end },
            sortBy: [SortDescriptor(\.timestamp)]
        )
    }

    /// Meals on `day` in the time zone each was logged in, oldest first.
    public static func on(_ day: LoggedDay, in context: ModelContext) throws -> [Meal] {
        try context.fetch(candidates(for: day)).filter { $0.loggedDay == day }
    }
}

extension Food {
    /// All foods by name. Filter with `matches(_:)` for search; the food list
    /// is small enough to filter in memory.
    public static var byName: FetchDescriptor<Food> {
        FetchDescriptor<Food>(sortBy: [SortDescriptor(\.name, comparator: .localizedStandard)])
    }

    /// Whether the food's name or brand match `text` (`SearchText.matches`).
    public func matches(_ text: String) -> Bool {
        SearchText.matches(text, name: name, brand: brand)
    }

    /// Foods matching `text`, by name.
    public static func matching(_ text: String, in context: ModelContext) throws -> [Food] {
        try context.fetch(byName).filter { $0.matches(text) }
    }
}

extension WeightEntry {
    public static var newestFirst: FetchDescriptor<WeightEntry> {
        FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
    }

    /// Weights from `start` (inclusive) to `end` (exclusive), newest first.
    public static func between(_ start: Date, and end: Date) -> FetchDescriptor<WeightEntry> {
        FetchDescriptor<WeightEntry>(
            predicate: #Predicate { $0.timestamp >= start && $0.timestamp < end },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
    }
}

extension CalorieGoal {
    /// Every goal, newest effective date first (the Settings history).
    public static var history: FetchDescriptor<CalorieGoal> {
        FetchDescriptor<CalorieGoal>(sortBy: [
            SortDescriptor(\.effectiveFrom, order: .reverse),
            SortDescriptor(\.createdAt, order: .reverse),
        ])
    }

    /// The goal in effect on `day`, if any.
    public static func inEffect(on day: LoggedDay, in context: ModelContext) throws -> CalorieGoal? {
        let goals = try context.fetch(history)
        guard let record = CalorieGoalSelector.goal(for: day, in: goals.map(\.record)) else { return nil }
        return goals.first { $0.record == record }
    }

    /// Sets the goal from `day` onwards. A goal already starting that day is
    /// updated rather than duplicated, so editing the goal twice in a day
    /// leaves one record. `source` says how it was set: `.weightGoal` only
    /// from the weight goal's Use This Goal. It replaces the day's earlier
    /// source, so a goal typed after Use This Goal reads as entered. During
    /// a `SetupHold`, another device's goal for that day stays as it is.
    @discardableResult
    public static func set(
        kilocalories: Double, from day: LoggedDay, source: CalorieGoalSource = .entered,
        timeZone: TimeZone = .current, in context: ModelContext
    ) throws -> CalorieGoal {
        let hold = SetupHold.current(for: context)
        if let existing = try context.fetch(history).first(where: { $0.effectiveDay == day }),
           hold?.owns(existing.createdAt) ?? true {
            existing.kilocalories = kilocalories
            existing.sourceRaw = source.storedValue
            return existing
        }
        let goal = CalorieGoal(effectiveFrom: day, timeZone: timeZone, kilocalories: kilocalories, source: source)
        context.insert(goal)
        hold?.add(goal.createdAt)
        return goal
    }
}

extension NutrientGoal {
    /// Every nutrient goal, newest effective date first. HealthCore's
    /// `NutrientGoalSelector` picks from their `record`s what a day or the
    /// Settings history shows.
    public static var history: FetchDescriptor<NutrientGoal> {
        FetchDescriptor<NutrientGoal>(sortBy: [
            SortDescriptor(\.effectiveFrom, order: .reverse),
            SortDescriptor(\.updatedAt, order: .reverse),
            SortDescriptor(\.createdAt, order: .reverse),
        ])
    }

    /// Sets the nutrient's goal from `day` onwards, in the nutrient's unit;
    /// `nil` clears it from that day, and earlier days keep theirs. A record
    /// already starting that day is updated and its duplicates are deleted,
    /// so a day has one per nutrient. During a `SetupHold`, another device's
    /// record for that day stays as it is. Call it inside
    /// `ModelContext.edit(undoManager:_:)`.
    @discardableResult
    public static func set(
        _ nutrient: Nutrient, amount: Double?, from day: LoggedDay,
        timeZone: TimeZone = .current, in context: ModelContext
    ) throws -> NutrientGoal {
        try set(nutrientRaw: nutrient.rawValue, amount: amount, from: day, timeZone: timeZone, in: context)
    }

    /// The same for a raw value, so a restore keeps a goal for a nutrient
    /// this version doesn't know.
    @discardableResult
    static func set(
        nutrientRaw: String, amount: Double?, from day: LoggedDay,
        timeZone: TimeZone, in context: ModelContext
    ) throws -> NutrientGoal {
        let hold = SetupHold.current(for: context)
        let existing = try context.fetch(history).filter {
            $0.nutrientRaw == nutrientRaw && $0.effectiveDay == day && (hold?.owns($0.createdAt) ?? true)
        }
        let record = NutrientGoalSelector.winner(nutrientRaw: nutrientRaw, on: day, in: existing.map(\.record))
        guard let winner = existing.first(where: { $0.record == record }) else {
            let goal = NutrientGoal(nutrientRaw: nutrientRaw, amount: amount, effectiveFrom: day, timeZone: timeZone)
            context.insert(goal)
            hold?.add(goal.createdAt)
            return goal
        }
        for duplicate in existing where duplicate !== winner {
            context.delete(duplicate)
        }
        winner.amount = amount
        winner.updatedAt = .now
        return winner
    }
}
