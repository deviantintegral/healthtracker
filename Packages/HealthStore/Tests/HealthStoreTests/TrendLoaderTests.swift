import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct TrendLoaderTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    // Thursday 3 December 2026.
    private let today = LoggedDay(year: 2026, month: 12, day: 3)
    private let bar = Food(name: "Bar", labelBasis: .serving(ServingSize(name: "1 bar")), nutrients: NutrientValues([.energy: 200, .protein: 10]))

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
        context.insert(bar)
    }

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    /// Logs `servings` bars in a meal at `timestamp` in `timeZone`.
    private func logMeal(at timestamp: Date, in timeZone: TimeZone, servings: Double = 1) throws {
        let meal = Meal(timestamp: timestamp, timeZone: timeZone)
        context.insert(meal)
        let entry = try FoodEntry.make(food: bar, amount: .servings(servings, servingName: "1 bar"))
        context.insert(entry)
        entry.meal = meal
    }

    private func report(_ range: TrendRange = .week) throws -> TrendReport {
        try TrendLoader.report(range: range, today: today, firstWeekday: 1, timeZone: toronto, in: context)
    }

    @Test func emptyStoreGivesAnEmptyReport() throws {
        let report = try report()
        #expect(report.buckets.count == 7)
        #expect(!report.hasLoggedDays)
        #expect(!report.weight.hasAnyWeighIns)
        #expect(!report.calories.hasGoal)
    }

    @Test func mealsLandOnTheDayOfTheirOwnTimeZone() throws {
        // 23:30 on 2 Dec in Toronto is 13:30 on 3 Dec in Tokyo.
        let instant = date("2026-12-03T04:30:00Z")
        try logMeal(at: instant, in: toronto)
        try logMeal(at: instant, in: tokyo, servings: 2)
        // 30 minutes before the range's first day (27 Nov) in Toronto: out.
        try logMeal(at: date("2026-11-27T04:30:00Z"), in: toronto, servings: 5)
        try context.save()

        let calories = try report().calories
        #expect(calories.point(containing: LoggedDay(year: 2026, month: 12, day: 2))?.eatenKilocalories == 200)
        #expect(calories.point(containing: today)?.eatenKilocalories == 400)
        #expect(calories.point(containing: LoggedDay(year: 2026, month: 11, day: 27))?.eatenKilocalories == nil)
        #expect(calories.summary.averageEatenKilocalories == 200)
    }

    @Test func duplicateActivityAndGoalChangesMidRange() throws {
        let dec1 = LoggedDay(year: 2026, month: 12, day: 1)
        try CalorieGoal.set(kilocalories: 2000, from: LoggedDay(year: 2026, month: 1, day: 1), timeZone: toronto, in: context)
        try CalorieGoal.set(kilocalories: 1800, from: dec1, timeZone: toronto, in: context)
        try DailyActivityStore.upsert(day: dec1, timeZone: toronto, activeKilocalories: 300, in: context)
        // A second device's record for the same day, synced in later.
        let duplicate = DailyActivity(day: dec1, timeZone: toronto, activeKilocalories: 450)
        duplicate.updatedAt = .now.addingTimeInterval(60)
        context.insert(duplicate)
        try context.save()

        let calories = try report().calories
        #expect(calories.point(containing: dec1.adding(days: -1))?.budgetKilocalories == 2000)
        // Same winner as DailyActivityStore.activity(for:): most recent.
        #expect(calories.point(containing: dec1)?.budgetKilocalories == 1800 + 450)
        #expect(try DailyActivityStore.activity(for: dec1, in: context)?.activeKilocalories == 450)
        // The loader never writes: the duplicate is still there.
        #expect(try context.fetchCount(FetchDescriptor<DailyActivity>()) == 2)
    }

    @Test func weightTrendIsSeededFromHistoryBeforeTheRange() throws {
        // 07:00 Toronto (12:00 UTC) weigh-ins.
        context.insert(WeightEntry(timestamp: date("2026-10-01T12:00:00Z"), kilograms: 90))
        context.insert(WeightEntry(timestamp: date("2026-12-02T12:00:00Z"), kilograms: 80))
        try context.save()

        let weight = try report().weight
        #expect(weight.readings.map(\.kilograms) == [80])
        #expect(weight.trend.first?.kilograms == 90)
        #expect(weight.change! < 0)
    }

    @Test func aYearOfMealsLoadsQuickly() throws {
        let first = today.adding(days: -370)
        for offset in 0...370 {
            let day = first.adding(days: offset)
            for hour in [8, 12, 18] {
                try logMeal(at: day.start(in: toronto).addingTimeInterval(Double(hour) * 3600), in: toronto)
            }
        }
        try context.save()

        let clock = ContinuousClock()
        var report: TrendReport?
        let elapsed = try clock.measure { report = try self.report(.year) }
        #expect(report?.calories.summary.averageEatenKilocalories == 600)
        // A generous bound: this guards against accidental quadratic work,
        // not CI runner speed.
        #expect(elapsed < .seconds(5), "Year load took \(elapsed)")
    }
}
