import Foundation
import HealthCore
import SwiftData

// The only ways to write `WeightGoal` and `UserProfile`. Each is a single
// record, but CloudKit forbids unique constraints, so two devices can each
// create one. Reads pick the same winner everywhere (latest `updatedAt`, then
// oldest `createdAt`), and writes update the winner and delete the others.
// Call the writes inside `ModelContext.edit(undoManager:_:)`.
//
// While a first launch's `SetupHold` is on, the writes leave records from
// other devices alone and keep one of this device's own beside them.

extension WeightGoal {
    /// Every goal record, the winner first.
    static var winnerFirst: FetchDescriptor<WeightGoal> {
        FetchDescriptor<WeightGoal>(sortBy: [
            SortDescriptor(\.updatedAt, order: .reverse),
            SortDescriptor(\.createdAt),
        ])
    }

    /// Goal weights closer than this (1 g) are the same goal, so a value
    /// that only went through a unit conversion doesn't reset the start.
    static let sameGoalTolerance = 0.001

    /// The user's weight goal, if one is set.
    public static func current(in context: ModelContext) throws -> WeightGoal? {
        try context.fetch(winnerFirst).first
    }

    /// Sets the weight goal, updating the current one or inserting it, and
    /// deletes duplicates. A new or changed goal weight records
    /// `trendKilograms` (the current trend weight) as the start; changing
    /// only the target day keeps the start. A goal with no start yet (set
    /// before there was a trend) gets `trendKilograms` as its start.
    @discardableResult
    public static func set(
        goalKilograms: Double,
        trendKilograms: Double?,
        targetDay: LoggedDay?,
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) throws -> WeightGoal {
        let existing = try context.fetch(winnerFirst)
        let hold = SetupHold.current(for: context)
        guard let winner = existing.first else {
            let goal = WeightGoal(goalKilograms: goalKilograms, startKilograms: trendKilograms, targetDay: targetDay, timeZone: timeZone)
            context.insert(goal)
            hold?.add(goal.createdAt)
            return goal
        }
        let goal: WeightGoal
        var changed = false
        if let hold, !hold.owns(winner.createdAt) {
            // Another device's goal: this device's own takes over from it.
            for own in existing where hold.owns(own.createdAt) {
                context.delete(own)
            }
            goal = WeightGoal(
                goalKilograms: winner.goalKilograms, startKilograms: winner.startKilograms,
                targetDay: winner.targetLoggedDay, timeZone: timeZone)
            context.insert(goal)
            hold.add(goal.createdAt)
            changed = true
        } else {
            goal = winner
            if hold == nil {
                for duplicate in existing.dropFirst() {
                    context.delete(duplicate)
                }
            }
        }
        if abs(goal.goalKilograms - goalKilograms) >= sameGoalTolerance {
            goal.goalKilograms = goalKilograms
            goal.startKilograms = trendKilograms
            changed = true
        } else if goal.startKilograms == nil, let trendKilograms {
            goal.startKilograms = trendKilograms
            changed = true
        }
        if goal.targetLoggedDay != targetDay {
            goal.targetDay = targetDay?.start(in: timeZone)
            goal.timeZoneIdentifier = timeZone.identifier
            changed = true
        }
        if changed {
            goal.updatedAt = .now
        }
        return goal
    }

    /// Removes the weight goal, duplicates included. During a `SetupHold`,
    /// only this device's own.
    public static func clear(in context: ModelContext) throws {
        let hold = SetupHold.current(for: context)
        for goal in try context.fetch(winnerFirst) where hold?.owns(goal.createdAt) ?? true {
            context.delete(goal)
        }
    }

    /// The goal as HealthCore's planner sees it. A goal set before there was
    /// a trend has no start, so `fallbackStartKilograms` stands in for it
    /// (`WeightGoalStatus` passes the trend when the goal was set); `nil` when
    /// neither is known.
    public func record(fallbackStartKilograms: Double?) -> WeightGoalRecord? {
        guard let start = startKilograms ?? fallbackStartKilograms else { return nil }
        return WeightGoalRecord(goalKilograms: goalKilograms, startKilograms: start, targetDay: targetLoggedDay)
    }
}

extension UserProfile {
    /// Every profile record, the winner first.
    static var winnerFirst: FetchDescriptor<UserProfile> {
        FetchDescriptor<UserProfile>(sortBy: [
            SortDescriptor(\.updatedAt, order: .reverse),
            SortDescriptor(\.createdAt),
        ])
    }

    /// The user's profile record, if one was ever saved.
    public static func current(in context: ModelContext) throws -> UserProfile? {
        try context.fetch(winnerFirst).first
    }

    /// The user's profile as HealthCore sees it; empty without a record.
    public static func bodyProfile(in context: ModelContext) throws -> BodyProfile {
        try current(in: context)?.profile ?? BodyProfile()
    }

    /// The record's values as HealthCore's `BodyProfile`.
    public var profile: BodyProfile {
        BodyProfile(birthDate: birthDate, sex: sex, heightCentimetres: heightCentimetres)
    }

    /// Changes the profile: `change` edits the current values (set a field to
    /// `nil` or `.notSet` to clear it, leave it to keep it). Updates the
    /// current record or inserts one, and deletes duplicates. Nothing is
    /// written when the values don't change.
    public static func update(in context: ModelContext, _ change: (inout BodyProfile) -> Void) throws {
        let existing = try context.fetch(winnerFirst)
        let hold = SetupHold.current(for: context)
        if hold == nil {
            for duplicate in existing.dropFirst() {
                context.delete(duplicate)
            }
        }
        let before = existing.first?.profile ?? BodyProfile()
        var after = before
        change(&after)
        guard after != before else { return }
        let record: UserProfile
        if let own = existing.first(where: { hold?.owns($0.createdAt) ?? true }) {
            record = own
        } else {
            record = UserProfile()
            context.insert(record)
            hold?.add(record.createdAt)
        }
        record.birthDate = after.birthDate
        record.sex = after.sex
        record.heightCentimetres = after.heightCentimetres
        record.updatedAt = .now
    }

    /// Fills the profile's empty fields from Apple Health's `health`; saved
    /// values stay. Call it inside `ModelContext.edit(undoManager:_:)`.
    ///
    /// With no record here, the user's own may still be on its way from
    /// another device. The new record is dated 1970, so that one wins when it
    /// arrives, and so does any later change.
    public static func fill(from health: BodyProfile, in context: ModelContext) throws {
        let isNew = try current(in: context) == nil
        try update(in: context) { $0 = $0.filling(from: health) }
        if isNew {
            try current(in: context)?.updatedAt = Date(timeIntervalSince1970: 0)
        }
    }
}
