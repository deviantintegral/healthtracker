import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct WidgetSnapshotStoreTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let today = LoggedDay(year: 2026, month: 3, day: 10)
    /// 12:30 in Toronto on `today`.
    private let now = try! Date("2026-03-10T16:30:00Z", strategy: .iso8601)

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func snapshot() throws -> WidgetSnapshot {
        try WidgetSnapshotStore.snapshot(now: now, timeZone: toronto, energyUnit: .kilojoules, in: context)
    }

    @Test func theSnapshotHoldsTheDaySummarysFigures() throws {
        let empty = try snapshot()
        #expect(empty.day == today)
        #expect(empty.eatenKilocalories == 0)
        #expect(empty.goalKilocalories == nil)
        #expect(empty.remainingKilocalories == nil)
        #expect(empty.protein.grams == 0)

        // Only the oats list protein, and neither lists fat.
        let oats = Food(name: "Oats", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 380, .protein: 13, .totalCarbohydrate: 60]))
        let apple = Food(name: "Apple", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 52, .totalCarbohydrate: 14]))
        for (food, timestamp) in [(oats, now), (apple, now), (oats, now.addingTimeInterval(-86400))] {
            let meal = Meal(timestamp: timestamp, timeZone: toronto, mealType: .lunch)
            context.insert(food)
            context.insert(meal)
            let entry = try FoodEntry.make(food: food, amount: .grams(100))
            context.insert(entry)
            entry.meal = meal
        }
        try CalorieGoal.set(kilocalories: 2000, from: today, timeZone: toronto, in: context)
        try DailyActivityStore.upsert(day: today, timeZone: toronto, activeKilocalories: 400, in: context)
        try context.save()

        let full = try snapshot()
        let summary = try DaySummary.load(day: today, in: context)
        #expect(full.eatenKilocalories == 432)
        #expect(full.eatenKilocalories == summary.eatenKilocalories)
        #expect(full.goalKilocalories == 2000)
        #expect(full.remainingKilocalories == 1968)
        #expect(full.protein == WidgetSnapshot.MacroTotal(grams: 13, isLowerBound: true))
        #expect(full.carbohydrate == WidgetSnapshot.MacroTotal(grams: 74, isLowerBound: false))
        #expect(full.fat == WidgetSnapshot.MacroTotal(grams: nil, isLowerBound: false))
        #expect(full.energyUnit == .kilojoules)
        #expect(full.createdAt == now)
        #expect(!context.hasChanges)
    }
}
