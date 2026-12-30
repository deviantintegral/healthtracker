import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// What the welcome writes while iCloud may still bring the user's data never
/// touches a record that arrived.
@MainActor
struct SetupHoldTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let hold: SetupHold
    private let today = LoggedDay(year: 2027, month: 6, day: 1)

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        context = container.mainContext
        hold = SetupHold(container)
        hold.begin()
    }

    /// Another device's records, saved underneath the main context as an
    /// import saves them, and last edited long ago.
    private func receive() throws {
        let other = ModelContext(container)
        let old = Date(timeIntervalSince1970: 1_700_000_000)
        let profile = UserProfile()
        profile.heightCentimetres = 168
        profile.sex = .female
        profile.createdAt = old
        profile.updatedAt = old
        other.insert(profile)
        let goal = WeightGoal(goalKilograms: 65, startKilograms: 72, targetDay: today.adding(days: 90), timeZone: .gmt)
        goal.createdAt = old
        goal.updatedAt = old
        other.insert(goal)
        let daily = CalorieGoal(effectiveFrom: today, timeZone: .gmt, kilocalories: 1900)
        daily.createdAt = old
        other.insert(daily)
        let sodium = NutrientGoal(nutrientRaw: Nutrient.sodium.rawValue, amount: 2300, effectiveFrom: today, timeZone: .gmt)
        sodium.createdAt = old
        sodium.updatedAt = old
        other.insert(sodium)
        other.insert(WeightEntry(timestamp: old, kilograms: 71.8))
        try other.save()
    }

    private func typeEverything(undoManager: UndoManager? = nil) {
        context.edit(undoManager: undoManager) { try? UserProfile.update(in: context) { $0.heightCentimetres = 180 } }
        context.edit(undoManager: undoManager) {
            _ = try? WeightGoal.set(goalKilograms: 80, trendKilograms: 85, targetDay: nil, timeZone: .gmt, in: context)
        }
        context.edit(undoManager: undoManager) {
            _ = try? CalorieGoal.set(kilocalories: 2500, from: today, timeZone: .gmt, in: context)
        }
        context.edit(undoManager: undoManager) {
            _ = try? NutrientGoal.set(.sodium, amount: 1500, from: today, timeZone: .gmt, in: context)
        }
        _ = context.edit(undoManager: undoManager) { WeightEntry.logFromWelcome(kilograms: 85, in: context) }
    }

    private func expectOnlyTheOtherDevicesData() throws {
        #expect(try context.fetch(FetchDescriptor<UserProfile>()).map(\.profile)
            == [BodyProfile(sex: .female, heightCentimetres: 168)])
        let goals = try context.fetch(FetchDescriptor<WeightGoal>())
        #expect(goals.map(\.goalKilograms) == [65])
        #expect(goals.first?.startKilograms == 72)
        #expect(goals.first?.targetLoggedDay == today.adding(days: 90))
        #expect(try context.fetch(FetchDescriptor<CalorieGoal>()).map(\.kilocalories) == [1900])
        #expect(try context.fetch(FetchDescriptor<NutrientGoal>()).map(\.amount) == [2300])
        #expect(try context.fetch(FetchDescriptor<WeightEntry>()).map(\.kilograms) == [71.8])
    }

    @Test(arguments: [true, false]) func usingTheSyncedDataLeavesItUntouched(typedFirst: Bool) throws {
        if typedFirst { typeEverything() }
        try receive()
        // Edited after the data landed and before the user answered.
        typeEverything()
        context.edit(undoManager: nil) { try? UserProfile.update(in: context) { $0.sex = .male } }
        // What was typed is what shows meanwhile.
        #expect(try UserProfile.bodyProfile(in: context) == BodyProfile(sex: .male, heightCentimetres: 180))
        #expect(try WeightGoal.current(in: context)?.goalKilograms == 80)
        #expect(try CalorieGoal.inEffect(on: today, in: context)?.kilocalories == 2500)
        #expect(try DaySummary.load(day: today, in: context).nutrientGoals[.sodium]?.amount == 1500)
        // Typing twice changed this device's own record, beside the other's.
        #expect(try context.fetchCount(FetchDescriptor<NutrientGoal>()) == 2)

        try context.edit(undoManager: nil) { try hold.discard(in: context) }
        try expectOnlyTheOtherDevicesData()
        // The deleted weigh-ins leave Apple Health too.
        #expect(try context.fetchCount(FetchDescriptor<PendingHealthDeletion>()) == (typedFirst ? 2 : 1))
        #expect(hold.records.isEmpty)
    }

    @Test func clearingTheGoalKeepsTheOtherDevices() throws {
        typeEverything()
        try receive()
        context.edit(undoManager: nil) { try? WeightGoal.clear(in: context) }
        #expect(try WeightGoal.current(in: context)?.goalKilograms == 65)
    }

    @Test func undoAndRedoStillKnowWhatTheWelcomeWrote() throws {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        func grouped(_ body: () -> Void) {
            undoManager.beginUndoGrouping()
            body()
            undoManager.endUndoGrouping()
        }
        try receive()
        grouped { typeEverything(undoManager: undoManager) }
        undoManager.undo()
        try expectOnlyTheOtherDevicesData()
        #expect(try !hold.hasRecords(in: context))
        undoManager.redo()
        #expect(try UserProfile.bodyProfile(in: context).heightCentimetres == 180)
        #expect(try hold.hasRecords(in: context))
        try context.edit(undoManager: nil) { try hold.discard(in: context) }
        try expectOnlyTheOtherDevicesData()
    }

    @Test func keepingTheWelcomeMakesItWin() throws {
        typeEverything()
        try receive()
        hold.end()
        #expect(try UserProfile.bodyProfile(in: context).heightCentimetres == 180)
        // The usual rule is back: the next edit settles the duplicates.
        context.edit(undoManager: nil) { try? UserProfile.update(in: context) { $0.sex = .male } }
        #expect(try context.fetch(FetchDescriptor<UserProfile>()).map(\.profile)
            == [BodyProfile(sex: .male, heightCentimetres: 180)])
        context.edit(undoManager: nil) {
            _ = try? NutrientGoal.set(.sodium, amount: 1800, from: today, timeZone: .gmt, in: context)
        }
        #expect(try context.fetch(FetchDescriptor<NutrientGoal>()).map(\.amount) == [1800])
    }

    @Test func theRecordsSurviveARelaunch() throws {
        let saved = SavedRecords()
        let first = SetupHold(container) { saved.records = $0 }
        first.begin()
        typeEverything()
        let stored = try JSONDecoder().decode(
            SetupHold.Records.self, from: JSONEncoder().encode(saved.records))
        #expect(stored == first.records)

        let next = SetupHold(container, records: stored)
        #expect(try next.hasRecords(in: context))
        #expect(try next.countsByICloudType(in: context)
            == ["CD_UserProfile": 1, "CD_WeightGoal": 1, "CD_CalorieGoal": 1, "CD_NutrientGoal": 1, "CD_WeightEntry": 1])
        #expect(try !UserData.exists(in: context, besides: next.records))
        try receive()
        #expect(try UserData.exists(in: context, besides: next.records))
        try context.edit(undoManager: nil) { try next.discard(in: context) }
        try expectOnlyTheOtherDevicesData()
    }

    @Test func weightsThisDeviceImportedFromHealthAreNotSyncedData() throws {
        let weight = WeightEntry(kilograms: 70)
        weight.origin = .health
        context.insert(weight)
        try context.save()
        #expect(try UserData.exists(in: context))
        #expect(try !UserData.exists(in: context, countingHealthWeights: false))
    }

    /// Core Data names a model's records `CD_` and the model's name.
    @Test func countsUseICloudsNames() throws {
        try receive()
        let counts = try UserData.countsByICloudType(in: context)
        #expect(counts.count == SchemaV18.mainStoreModels.count)
        #expect(counts["CD_WeightEntry"] == 1)
        #expect(counts["CD_UserProfile"] == 1)
        #expect(counts["CD_FoodEntry"] == 0)
        let entities = try HealthStoreContainer.mainManagedObjectModel().entities.compactMap(\.name)
        #expect(Set(counts.keys) == Set(entities.map { "CD_\($0)" }))
    }
}

private final class SavedRecords: @unchecked Sendable {
    var records = SetupHold.Records()
}
