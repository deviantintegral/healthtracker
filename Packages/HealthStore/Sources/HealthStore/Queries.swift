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

extension SchemaV8.Meal {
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

extension SchemaV8.Food {
    /// All foods by name. Filter with `matches(_:)` for search; the food list
    /// is small enough to filter in memory.
    public static var byName: FetchDescriptor<Food> {
        FetchDescriptor<Food>(sortBy: [SortDescriptor(\.name, comparator: .localizedStandard)])
    }

    /// Case- and diacritic-insensitive match on name or brand: the text
    /// anywhere in either, or every word of it starting a word of them in
    /// any order, as reference food search matches ("apple raw" finds
    /// "Apple, raw, with skin"). An empty search matches everything.
    public func matches(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return true }
        if name.localizedStandardContains(text) || (brand?.localizedStandardContains(text) ?? false) { return true }
        let queryWords = SearchText.words(in: text)
        guard !queryWords.isEmpty else { return false }
        let words = SearchText.words(in: name) + SearchText.words(in: brand ?? "")
        return queryWords.allSatisfy { query in words.contains { $0.hasPrefix(query) } }
    }

    /// Foods matching `text`, by name.
    public static func matching(_ text: String, in context: ModelContext) throws -> [Food] {
        try context.fetch(byName).filter { $0.matches(text) }
    }
}

extension SchemaV8.WeightEntry {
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

extension SchemaV8.CalorieGoal {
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
    /// leaves one record.
    @discardableResult
    public static func set(kilocalories: Double, from day: LoggedDay, timeZone: TimeZone = .current, in context: ModelContext) throws -> CalorieGoal {
        if let existing = try context.fetch(history).first(where: { $0.effectiveDay == day }) {
            existing.kilocalories = kilocalories
            return existing
        }
        let goal = CalorieGoal(effectiveFrom: day, timeZone: timeZone, kilocalories: kilocalories)
        context.insert(goal)
        return goal
    }
}
