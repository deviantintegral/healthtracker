import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// `WeightGoal` and `UserProfile`: one record each, read and written through
/// their helpers, which settle sync duplicates.
@MainActor
struct WeightGoalStoreTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let june1 = LoggedDay(year: 2027, month: 6, day: 1)

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func goal(_ kilograms: Double, created: TimeInterval, updated: TimeInterval) -> WeightGoal {
        let goal = WeightGoal(goalKilograms: kilograms, startKilograms: 90, targetDay: nil, timeZone: toronto)
        goal.createdAt = Date(timeIntervalSince1970: created)
        goal.updatedAt = Date(timeIntervalSince1970: updated)
        context.insert(goal)
        return goal
    }

    /// Saves, then counts the stored records.
    private func count<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try context.save()
        return try context.fetchCount(FetchDescriptor<M>())
    }

    @Test func readsPickTheLatestUpdateThenTheOldestAndWritesDeleteTheRest() throws {
        _ = goal(70, created: 200, updated: 1_000)
        _ = goal(71, created: 100, updated: 1_000)
        _ = goal(72, created: 50, updated: 500)
        try context.save()
        #expect(try WeightGoal.current(in: context)?.goalKilograms == 71)

        // Changing only the date keeps the winner's goal and start.
        try WeightGoal.set(goalKilograms: 71, trendKilograms: 85, targetDay: june1, timeZone: toronto, in: context)
        #expect(try count(WeightGoal.self) == 1)
        let kept = try #require(try WeightGoal.current(in: context))
        #expect(kept.goalKilograms == 71)
        #expect(kept.startKilograms == 90)
        #expect(kept.targetLoggedDay == june1)

        // Profiles settle the same way.
        for created in [200.0, 100.0] {
            let profile = UserProfile()
            profile.heightCentimetres = created
            profile.createdAt = Date(timeIntervalSince1970: created)
            profile.updatedAt = Date(timeIntervalSince1970: 1_000)
            context.insert(profile)
        }
        try context.save()
        #expect(try UserProfile.current(in: context)?.heightCentimetres == 100)
        try UserProfile.update(in: context) { $0.sex = .male }
        #expect(try count(UserProfile.self) == 1)
        #expect(try UserProfile.bodyProfile(in: context) == BodyProfile(sex: .male, heightCentimetres: 100))
    }

    @Test func aChangedGoalWeightRecordsTheTrendAsItsStart() throws {
        let first = try WeightGoal.set(goalKilograms: 75, trendKilograms: 82, targetDay: june1, timeZone: toronto, in: context)
        #expect(first.record(fallbackStartKilograms: 80) == WeightGoalRecord(goalKilograms: 75, startKilograms: 82, targetDay: june1))

        // A new goal weight restarts from today's trend.
        try WeightGoal.set(goalKilograms: 73, trendKilograms: 80, targetDay: june1, timeZone: toronto, in: context)
        // Removing the date keeps the start.
        try WeightGoal.set(goalKilograms: 73, trendKilograms: 78, targetDay: nil, timeZone: toronto, in: context)
        let goal = try #require(try WeightGoal.current(in: context))
        #expect(try count(WeightGoal.self) == 1)
        #expect(goal.record(fallbackStartKilograms: 78) == WeightGoalRecord(goalKilograms: 73, startKilograms: 80))
    }

    @Test func aGoalSetWithoutATrendTakesTheFirstTrendAsItsStart() throws {
        let goal = try WeightGoal.set(goalKilograms: 60, trendKilograms: nil, targetDay: nil, in: context)
        #expect(goal.startKilograms == nil)
        #expect(goal.record(fallbackStartKilograms: nil) == nil)
        #expect(goal.record(fallbackStartKilograms: 64)?.startKilograms == 64)

        try WeightGoal.set(goalKilograms: 60, trendKilograms: 65, targetDay: nil, in: context)
        #expect(goal.startKilograms == 65)
    }

    @Test func clearRemovesEveryGoal() throws {
        _ = goal(70, created: 100, updated: 100)
        _ = goal(71, created: 200, updated: 200)
        try WeightGoal.clear(in: context)
        #expect(try count(WeightGoal.self) == 0)
        #expect(try WeightGoal.current(in: context) == nil)
    }

    @Test func profileUpdatesChangeOnlyTheGivenFields() throws {
        // An update that changes nothing stores nothing.
        try UserProfile.update(in: context) { _ in }
        #expect(try count(UserProfile.self) == 0)

        let birth = Date(timeIntervalSince1970: 315_532_800)
        try UserProfile.update(in: context) {
            $0.birthDate = birth
            $0.sex = .female
            $0.heightCentimetres = 165
        }
        try UserProfile.update(in: context) { $0.heightCentimetres = 166 }
        #expect(try UserProfile.bodyProfile(in: context) == BodyProfile(birthDate: birth, sex: .female, heightCentimetres: 166))

        // Fields clear to nil and Not Set.
        try UserProfile.update(in: context) {
            $0.birthDate = nil
            $0.sex = .notSet
        }
        let profile = try #require(try UserProfile.current(in: context))
        #expect(profile.profile == BodyProfile(heightCentimetres: 166))
        #expect(profile.sexRaw == nil)
        #expect(try count(UserProfile.self) == 1)
    }

    /// A device fills the profile from Apple Health before the user's own
    /// profile, saved earlier on another device, arrives through iCloud.
    @Test func aProfileSavedElsewhereWinsOverAnEarlierFill() throws {
        let health = BodyProfile(birthDate: Date(timeIntervalSince1970: 0), sex: .male, heightCentimetres: 180)
        try UserProfile.fill(from: health, in: context)
        #expect(try UserProfile.bodyProfile(in: context) == health)

        let typed = UserProfile()
        typed.heightCentimetres = 168
        typed.updatedAt = Date(timeIntervalSinceNow: -30 * 24 * 3600)
        context.insert(typed)
        #expect(try UserProfile.bodyProfile(in: context) == BodyProfile(heightCentimetres: 168))

        // With the user's profile here, a fill only adds to it.
        try UserProfile.fill(from: health, in: context)
        #expect(try UserProfile.bodyProfile(in: context)
            == BodyProfile(birthDate: health.birthDate, sex: .male, heightCentimetres: 168))
        #expect(try count(UserProfile.self) == 1)
    }

    @Test func aChangeAfterAFillIsNewAndAnEmptyFillWritesNothing() throws {
        try UserProfile.fill(from: BodyProfile(), in: context)
        #expect(try count(UserProfile.self) == 0)

        try UserProfile.fill(from: BodyProfile(heightCentimetres: 180), in: context)
        try UserProfile.update(in: context) { $0.heightCentimetres = 179 }
        let profile = try #require(try UserProfile.current(in: context))
        #expect(profile.updatedAt.timeIntervalSinceNow > -60)
    }
}
