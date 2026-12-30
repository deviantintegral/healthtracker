import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// `NutrientGoal.set` and what `DaySummary` shows of it. Undo is in
/// `ModelUndoTests`, and a first launch's hold in `SetupHoldTests`.
@MainActor
struct NutrientGoalStoreTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let march1 = LoggedDay(year: 2026, month: 3, day: 1)

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func amount(_ nutrient: Nutrient, on day: LoggedDay) throws -> Double? {
        try DaySummary.load(day: day, in: context).nutrientGoals[nutrient]?.amount
    }

    @Test func aDayHasOneRecordPerNutrientAndPastDaysKeepTheirGoal() throws {
        let march11 = march1.adding(days: 10)
        try NutrientGoal.set(.protein, amount: 100, from: march1, timeZone: toronto, in: context)
        let first = try NutrientGoal.set(.protein, amount: 110, from: march11, timeZone: toronto, in: context)
        let written = first.updatedAt
        let second = try NutrientGoal.set(.protein, amount: 120, from: march11, timeZone: toronto, in: context)
        #expect(second === first)
        #expect(second.updatedAt > written)
        try NutrientGoal.set(.sodium, amount: 2300, from: march11, timeZone: toronto, in: context)
        try context.save()

        #expect(try context.fetchCount(NutrientGoal.history) == 3)
        #expect(try amount(.protein, on: march1.adding(days: -1)) == nil)
        #expect(try amount(.protein, on: march1.adding(days: 5)) == 100)
        #expect(try amount(.sodium, on: march1.adding(days: 5)) == nil)
        #expect(try amount(.protein, on: march1.adding(days: 30)) == 120)
        #expect(try amount(.sodium, on: march1.adding(days: 30)) == 2300)

        // Clearing is a record of its own, so earlier days keep their goal.
        let march21 = march1.adding(days: 20)
        try NutrientGoal.set(.protein, amount: nil, from: march21, timeZone: toronto, in: context)
        try context.save()
        #expect(try amount(.protein, on: march21) == nil)
        #expect(try amount(.protein, on: march21.adding(days: -1)) == 120)
        #expect(try amount(.sodium, on: march21) == 2300)
        // Set again the same day, it takes the cleared record's place.
        try NutrientGoal.set(.protein, amount: 90, from: march21, timeZone: toronto, in: context)
        try context.save()
        #expect(try amount(.protein, on: march21) == 90)
        #expect(try context.fetchCount(NutrientGoal.history) == 4)
    }

    @Test func aDaysDuplicatesAreReadPastAndTheNextWriteDeletesThem() throws {
        // Two devices' records of one day, each in its own time zone. The
        // one created first was corrected last.
        let old = Date(timeIntervalSince1970: 1_772_000_000)
        func insert(_ raw: String, _ amount: Double, from day: LoggedDay, zone: String, created: TimeInterval, updated: TimeInterval) {
            let goal = NutrientGoal(
                nutrientRaw: raw, amount: amount, effectiveFrom: day, timeZone: TimeZone(identifier: zone)!)
            goal.createdAt = old.addingTimeInterval(created)
            goal.updatedAt = old.addingTimeInterval(updated)
            context.insert(goal)
        }
        let sodium = Nutrient.sodium.rawValue
        insert(sodium, 2000, from: march1, zone: "America/Toronto", created: 0, updated: 60)
        insert(sodium, 2300, from: march1, zone: "Asia/Tokyo", created: 30, updated: 30)
        // Neither another day's goal nor another nutrient's is a duplicate.
        insert(sodium, 1800, from: march1.adding(days: -1), zone: "America/Toronto", created: 0, updated: 0)
        insert(Nutrient.protein.rawValue, 120, from: march1, zone: "America/Toronto", created: 0, updated: 0)
        // A nutrient only a newer app knows.
        insert("somethingNewer", 5, from: march1, zone: "America/Toronto", created: 0, updated: 0)
        try context.save()
        #expect(try amount(.sodium, on: march1) == 2000)

        let kept = try NutrientGoal.set(.sodium, amount: 1500, from: march1, timeZone: toronto, in: context)
        try context.save()
        #expect(kept.createdAt == old)
        let left = try context.fetch(NutrientGoal.history)
        #expect(Set(left.map { "\($0.nutrientRaw) \($0.amount ?? 0)" })
            == ["sodium 1500.0", "sodium 1800.0", "protein 120.0", "somethingNewer 5.0"])
        #expect(try amount(.sodium, on: march1.adding(days: -1)) == 1800)

        // A restore writes the unknown one by its raw value. No screen has it.
        try NutrientGoal.set(nutrientRaw: "somethingNewer", amount: 6, from: march1, timeZone: toronto, in: context)
        try context.save()
        #expect(try context.fetchCount(NutrientGoal.history) == 4)
        #expect(try Set(DaySummary.load(day: march1, in: context).nutrientGoals.keys) == [.protein, .sodium])
    }

    @Test func daySummarySaysWhereTheDayStandsAgainstItsGoals() throws {
        let soup = Food(name: "Soup", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 40, .protein: 10, .sodium: 300]))
        let apple = Food(
            name: "Apple", labelBasis: .serving(ServingSize(name: "1 apple")), nutrients: NutrientValues([.energy: 95, .sodium: 0]))
        let meal = Meal(timestamp: try Date("2026-03-01T13:00:00Z", strategy: .iso8601), timeZone: toronto)
        context.insert(soup)
        context.insert(apple)
        context.insert(meal)
        for (food, amount) in [(soup, EntryAmount.grams(200)), (apple, .servings(1, servingName: "1 apple"))] {
            let entry = try FoodEntry.make(food: food, amount: amount)
            context.insert(entry)
            entry.meal = meal
        }
        try NutrientGoal.set(.protein, amount: 120, from: march1.adding(days: -3), timeZone: toronto, in: context)
        try NutrientGoal.set(.sodium, amount: 2300, from: march1, timeZone: toronto, in: context)
        try context.save()

        let summary = try DaySummary.load(day: march1, in: context)
        #expect(summary.nutrientGoals[.protein]?.effectiveFrom == march1.adding(days: -3))
        #expect(summary.nutrientGoals[.sodium]?.effectiveFrom == march1)
        // The apple doesn't list protein, so the total is a lower bound.
        let protein = try #require(summary.nutrientProgress(.protein))
        #expect(protein.total == 20)
        #expect(protein.isIncomplete)
        #expect(protein.state == .unsettled)
        let sodium = try #require(summary.nutrientProgress(.sodium))
        #expect(sodium.kind == .limit)
        #expect(sodium.state == .underLimit(1700))
        #expect(summary.nutrientProgress(.energy) == nil)

        // The day before has only the protein goal, and no food.
        let earlier = try DaySummary.load(day: march1.adding(days: -1), in: context)
        #expect(earlier.nutrientProgress(.protein)?.state == .notListed)
        #expect(earlier.nutrientProgress(.sodium) == nil)
    }
}
