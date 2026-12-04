import Foundation
import HealthCore
import SwiftData

/// The only way to write `DailyActivity` records.
///
/// CloudKit forbids unique constraints, so two devices can each create a
/// record for the same day. Reads pick a deterministic winner (most recently
/// updated) and writes merge any duplicates into it.
public enum DailyActivityStore {
    /// The record for `day`, if any.
    public static func activity(for day: LoggedDay, in context: ModelContext) throws -> DailyActivity? {
        try records(for: day, in: context).first
    }

    /// Sets `day`'s Active Energy, updating the existing record or inserting
    /// one, and deletes duplicates for the same day.
    @discardableResult
    public static func upsert(day: LoggedDay, timeZone: TimeZone, activeKilocalories: Double, in context: ModelContext) throws -> DailyActivity {
        let existing = try records(for: day, in: context)
        let record: DailyActivity
        if let winner = existing.first {
            record = winner
            for duplicate in existing.dropFirst() {
                context.delete(duplicate)
            }
        } else {
            record = DailyActivity(day: day, timeZone: timeZone, activeKilocalories: activeKilocalories)
            context.insert(record)
        }
        record.activeKilocalories = activeKilocalories
        record.updatedAt = .now
        return record
    }

    /// Active Energy for each day from `first` through `last` that has a
    /// record, picking the same winner as `activity(for:in:)` when sync
    /// created duplicates.
    public static func activity(from first: LoggedDay, through last: LoggedDay, in context: ModelContext) throws -> [LoggedDay: Double] {
        let (start, end) = DayWindow.bounds(from: first, through: last)
        let descriptor = FetchDescriptor<DailyActivity>(
            predicate: #Predicate { $0.day >= start && $0.day < end },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        var result: [LoggedDay: Double] = [:]
        for record in try context.fetch(descriptor) {
            let day = record.loggedDay
            guard first <= day, day <= last, result[day] == nil else { continue }
            result[day] = record.activeKilocalories
        }
        return result
    }

    /// Records on `day`, winner first.
    static func records(for day: LoggedDay, in context: ModelContext) throws -> [DailyActivity] {
        let (start, end) = DayWindow.bounds(for: day)
        let descriptor = FetchDescriptor<DailyActivity>(
            predicate: #Predicate { $0.day >= start && $0.day < end },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        return try context.fetch(descriptor).filter { $0.loggedDay == day }
    }
}
