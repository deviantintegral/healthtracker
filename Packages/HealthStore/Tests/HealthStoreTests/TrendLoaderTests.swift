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
        #expect(report.loggedFood == .nothing)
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

    @Test func chartsStartAtTheFirstLoggedMealUnlessHistoryIsLonger() throws {
        // First meal on Wednesday 4 November: 6 Months starts at its week
        // (Sunday 1 November), with no number changed.
        try logMeal(at: date("2026-11-04T17:00:00Z"), in: toronto)
        try logMeal(at: date("2026-12-02T17:00:00Z"), in: toronto)
        // Empty meals before it (sync leftovers) aren't logged food.
        for day in 1...9 {
            context.insert(Meal(timestamp: date("2026-10-0\(day)T17:00:00Z"), timeZone: toronto))
        }
        try context.save()

        let clamped = try report(.sixMonths)
        #expect(clamped.buckets.count == 26)
        #expect(clamped.chartStart == LoggedDay(year: 2026, month: 11, day: 1))
        #expect(clamped.visibleBuckets.count == 5)
        #expect(try report(.week).visibleBuckets.count == 7)

        // A meal before the range: the whole range again.
        try logMeal(at: date("2026-01-15T17:00:00Z"), in: toronto)
        try context.save()
        let full = try report(.sixMonths)
        #expect(full.visibleBuckets == full.buckets)
        #expect(full.calories == clamped.calories)
    }

    @Test func allIsYearUntilHistoryIsLongerThenLoadsEveryMonth() throws {
        try logMeal(at: date("2026-11-04T17:00:00Z"), in: toronto)
        try logMeal(at: date("2026-12-02T17:00:00Z"), in: toronto, servings: 2)
        try context.save()

        // A history inside Year: All is Year.
        let short = try report(.all)
        let year = try report(.year)
        #expect(short.buckets == year.buckets)
        #expect(short.visibleBuckets == year.visibleBuckets)
        #expect(short.calories == year.calories)

        // A weigh-in in March 2024 (07:00 Toronto): months from then on,
        // with meals from before Year's start loaded too.
        context.insert(WeightEntry(timestamp: date("2024-03-10T12:00:00Z"), kilograms: 90))
        try logMeal(at: date("2025-06-10T17:00:00Z"), in: toronto, servings: 3)
        try context.save()

        let long = try report(.all)
        #expect(long.granularity == .month)
        #expect(long.chartStart == LoggedDay(year: 2024, month: 3, day: 1))
        // March 2024 to December 2026.
        #expect(long.buckets.count == 34)
        #expect(long.visibleBuckets == long.buckets)
        #expect(long.calories.point(containing: LoggedDay(year: 2025, month: 6, day: 10))?.eatenKilocalories == 600)
        #expect(long.calories.point(containing: LoggedDay(year: 2026, month: 11, day: 4))?.eatenKilocalories == 200)
        #expect(long.calories.summary.averageEatenKilocalories == 400)
        #expect(long.weight.readings.map(\.bucket.start) == [LoggedDay(year: 2024, month: 3, day: 1)])
        // Year is unchanged by the longer history, apart from its start.
        #expect(try report(.year).calories == year.calories)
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
        #expect(calories.point(containing: dec1)?.budgetKilocalories == 2250.0)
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

    @Test func syncDuplicatedHealthWeightsCountOnce() throws {
        let sample = UUID()
        for _ in 0..<2 {
            // Two devices imported the same Health sample before either
            // merge ran.
            let weight = WeightEntry(timestamp: date("2026-12-02T12:00:00Z"), kilograms: 80)
            weight.origin = .health
            weight.healthSampleUUID = sample
            context.insert(weight)
        }
        context.insert(WeightEntry(timestamp: date("2026-12-02T23:00:00Z"), kilograms: 81))
        try context.save()

        #expect(try report().weight.readings.map(\.kilograms).sorted() == [80, 81])
        // The loader never writes: both duplicates are still there.
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 3)
    }

    @Test func changeTokenFollowsEveryInputAndIgnoresOrder() throws {
        try logMeal(at: date("2026-12-02T17:00:00Z"), in: toronto)
        let weight = WeightEntry(timestamp: date("2026-12-02T12:00:00Z"), kilograms: 80)
        context.insert(weight)
        try context.save()

        func token(reversed: Bool = false) throws -> Int {
            func fetch<T: PersistentModel>(_ type: T.Type) throws -> [T] {
                let all = try context.fetch(FetchDescriptor<T>())
                return reversed ? all.reversed() : all
            }
            return TrendLoader.changeToken(
                meals: try fetch(Meal.self),
                entries: try fetch(FoodEntry.self),
                activities: try fetch(DailyActivity.self),
                weights: try fetch(WeightEntry.self),
                goals: try fetch(CalorieGoal.self)
            )
        }

        var previous = try token()
        #expect(try token(reversed: true) == previous)
        #expect(try token() == previous)

        func expectChange(_ change: () throws -> Void, _ comment: Comment) throws {
            try change()
            try context.save()
            let next = try token()
            #expect(next != previous, comment)
            previous = next
        }
        let entry = try #require(try context.fetch(FetchDescriptor<FoodEntry>()).first)
        try expectChange({ try entry.setAmount(.servings(2, servingName: "1 bar")) }, "entry amount")
        try expectChange({ try weight.update(kilograms: 79) }, "weight")
        try expectChange({ _ = try CalorieGoal.set(kilocalories: 1900, from: today, timeZone: toronto, in: context) }, "goal")
        try expectChange({ try DailyActivityStore.upsert(day: today, timeZone: toronto, activeKilocalories: 300, in: context) }, "activity")
        let meal = try #require(entry.meal)
        try expectChange({ meal.setTimestamp(date("2026-12-02T18:00:00Z")) }, "meal time")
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
