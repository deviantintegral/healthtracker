import Foundation
import SwiftData
import Synchronization

/// Keeps what a first launch's welcome writes apart from what iCloud brings,
/// so the user can still choose the other device's data.
///
/// `UserProfile`, `WeightGoal`, a day's `CalorieGoal` and a nutrient's
/// `NutrientGoal` for a day are each one record, and their writes normally
/// change the current record and delete duplicates. While a hold is on for a
/// container, `UserProfile.update`, `WeightGoal.set` and `clear`,
/// `CalorieGoal.set` and `NutrientGoal.set` never change or delete a record
/// this device didn't create: they write one of their own beside it, which is
/// newer, so it's what screens show. `discard(in:)` then deletes only this
/// device's records, and `end()` keeps them, with the usual rules from then on.
///
/// The app saves `Records`, so a welcome left half done can go on at the next
/// launch.
public final class SetupHold: Sendable {
    /// Which records the welcome created here. They're named by values that
    /// Undo and Redo restore, unlike a persistent identifier.
    public struct Records: Codable, Equatable, Sendable {
        /// The `createdAt` of profiles, weight goals, daily goals and
        /// nutrient goals.
        var createdAt: Set<Date> = []
        /// The `syncID` of weigh-ins.
        var weights: Set<UUID> = []

        public init() {}

        public var isEmpty: Bool { createdAt.isEmpty && weights.isEmpty }
    }

    private static let active = Mutex<[ObjectIdentifier: SetupHold]>([:])

    private let container: ModelContainer
    private let state: Mutex<Records>
    private let save: @Sendable (Records) -> Void

    /// `records` are those of an earlier launch. `save` gets every change.
    public init(
        _ container: ModelContainer, records: Records = Records(), save: @escaping @Sendable (Records) -> Void = { _ in }
    ) {
        self.container = container
        self.save = save
        state = Mutex(records)
    }

    public var records: Records { state.withLock { $0 } }

    /// The hold that is on for `context`'s container, if any.
    static func current(for context: ModelContext) -> SetupHold? {
        active.withLock { $0[ObjectIdentifier(context.container)] }
    }

    /// Turns the hold on.
    public func begin() {
        Self.active.withLock { $0[ObjectIdentifier(container)] = self }
    }

    /// Turns the hold off and forgets the records: they're the user's now.
    public func end() {
        Self.active.withLock { active in
            let id = ObjectIdentifier(container)
            if active[id] === self { active[id] = nil }
        }
        change { $0 = Records() }
    }

    /// Whether any of the records still exists (Undo may have deleted them).
    public func hasRecords(in context: ModelContext) throws -> Bool {
        try countsByICloudType(in: context).values.contains { $0 > 0 }
    }

    /// How many of the records exist, named as `UserData.countsByICloudType`
    /// names them.
    public func countsByICloudType(in context: ModelContext) throws -> [String: Int] {
        let records = records
        guard !records.isEmpty else { return [:] }
        return [
            UserData.iCloudType(UserProfile.self): try profiles(records, in: context).count,
            UserData.iCloudType(WeightGoal.self): try weightGoals(records, in: context).count,
            UserData.iCloudType(CalorieGoal.self): try calorieGoals(records, in: context).count,
            UserData.iCloudType(NutrientGoal.self): try nutrientGoals(records, in: context).count,
            UserData.iCloudType(WeightEntry.self): try weights(records, in: context).count,
        ]
    }

    /// Deletes what the welcome wrote here and nothing else, then ends the
    /// hold. A weigh-in is deleted from Apple Health too. Call it inside
    /// `ModelContext.edit(undoManager:_:)`.
    public func discard(in context: ModelContext) throws {
        let records = records
        for profile in try profiles(records, in: context) { context.delete(profile) }
        for goal in try weightGoals(records, in: context) { context.delete(goal) }
        for goal in try calorieGoals(records, in: context) { context.delete(goal) }
        for goal in try nutrientGoals(records, in: context) { context.delete(goal) }
        for weight in try weights(records, in: context) {
            try HealthRecords.delete(weight, in: context)
        }
        end()
    }

    func owns(_ createdAt: Date) -> Bool {
        state.withLock { $0.createdAt.contains(createdAt) }
    }

    func add(_ createdAt: Date) {
        change { $0.createdAt.insert(createdAt) }
    }

    fileprivate func add(weight syncID: UUID) {
        change { $0.weights.insert(syncID) }
    }

    private func change(_ body: (inout Records) -> Void) {
        let changed: Records? = state.withLock { records in
            let before = records
            body(&records)
            return records == before ? nil : records
        }
        if let changed { save(changed) }
    }

    // Few of each exist, except weights, so those are fetched by ID.

    private func profiles(_ records: Records, in context: ModelContext) throws -> [UserProfile] {
        try context.fetch(FetchDescriptor<UserProfile>()).filter { records.createdAt.contains($0.createdAt) }
    }

    private func weightGoals(_ records: Records, in context: ModelContext) throws -> [WeightGoal] {
        try context.fetch(FetchDescriptor<WeightGoal>()).filter { records.createdAt.contains($0.createdAt) }
    }

    private func calorieGoals(_ records: Records, in context: ModelContext) throws -> [CalorieGoal] {
        try context.fetch(FetchDescriptor<CalorieGoal>()).filter { records.createdAt.contains($0.createdAt) }
    }

    private func nutrientGoals(_ records: Records, in context: ModelContext) throws -> [NutrientGoal] {
        try context.fetch(FetchDescriptor<NutrientGoal>()).filter { records.createdAt.contains($0.createdAt) }
    }

    private func weights(_ records: Records, in context: ModelContext) throws -> [WeightEntry] {
        try records.weights.flatMap { id in
            try context.fetch(FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.syncID == id }))
        }
        .filter { $0.origin == .app }
    }
}

extension WeightEntry {
    /// Logs the welcome's Current Weight. While iCloud may still bring the
    /// user's data, `SetupHold` remembers the weigh-in as the welcome's.
    @discardableResult
    public static func logFromWelcome(kilograms: Double, in context: ModelContext) -> WeightEntry {
        let entry = log(kilograms: kilograms, in: context)
        SetupHold.current(for: context)?.add(weight: entry.syncID)
        return entry
    }
}
