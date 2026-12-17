import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// `WeightGoalStatus.load` and where its result goes: the Trends chart's goal
/// line and the watch snapshot's goal fields.
@MainActor
struct WeightGoalStatusTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let today = LoggedDay(year: 2026, month: 12, day: 3)
    private let ten = Food(name: "Feast", labelBasis: .serving(ServingSize(name: "1 feast")), nutrients: NutrientValues([.energy: 200]))

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
        context.insert(ten)
    }

    private func noon(_ day: LoggedDay) -> Date {
        day.start(in: toronto).addingTimeInterval(12 * 3600)
    }

    /// 80 kg on each of the 40 days up to and including today.
    private func seedSteadyWeight() {
        for offset in 0..<40 {
            WeightEntry.log(kilograms: 80, at: noon(today.adding(days: -offset)), in: context)
        }
    }

    /// 10 servings (2,000 kcal) logged and 500 kcal of Active Energy on each
    /// of the 28 days before today: learned maintenance 1,500 with a steady trend.
    private func seedLoggedWindow() throws {
        for offset in 1...28 {
            let day = today.adding(days: -offset)
            let meal = Meal(timestamp: noon(day), timeZone: toronto)
            context.insert(meal)
            let entry = try FoodEntry.make(food: ten, amount: .servings(10, servingName: "1 feast"))
            context.insert(entry)
            entry.meal = meal
            try DailyActivityStore.upsert(day: day, timeZone: toronto, activeKilocalories: 500, in: context)
        }
    }

    private func load() throws -> WeightGoalStatus {
        try context.save()
        return try WeightGoalStatus.load(today: today, timeZone: toronto, in: context)
    }

    @Test func withNoGoalTheEstimateIsStillThereButThePlanIsNot() throws {
        seedSteadyWeight()
        try UserProfile.update(in: context) {
            $0.sex = .male
            $0.heightCentimetres = 180
            $0.birthDate = LoggedDay(year: 1990, month: 6, day: 15).start(in: toronto)
        }
        try CalorieGoal.set(kilocalories: 2000, from: today, timeZone: toronto, in: context)

        let status = try load()
        // Nothing logged: the formula, from the trend weight and the age (36).
        let resting = 10 * 80 + 6.25 * 180 - 5 * 36 + GoalConstants.mifflinStJeorSexOffset(.male)
        let estimate = try #require(status.maintenance.estimate)
        #expect(estimate.source == .formula)
        #expect(abs(estimate.kilocaloriesPerDay - resting * GoalConstants.sedentaryActivityFactor) < 0.001)
        #expect(abs(try #require(status.trendKilograms) - 80) < 0.001)
        #expect(status.sex == .male)
        #expect(status.calorieGoal == 2000)
        #expect(status.goal == nil)
        #expect(status.plan == nil)
        #expect(status.summary == nil)
    }

    @Test func aLoggedWindowLearnsMaintenanceAndABeforeADateGoalRecommends() throws {
        seedSteadyWeight()
        try seedLoggedWindow()
        // 5 kg in 77 days is 500 kcal a day below maintenance.
        let target = today.adding(days: 77)
        try WeightGoal.set(goalKilograms: 75, trendKilograms: 80, targetDay: target, timeZone: toronto, in: context)

        let status = try load()
        let estimate = try #require(status.maintenance.estimate)
        #expect(estimate.source == .learned)
        #expect(abs(estimate.kilocaloriesPerDay - 1500) < 0.5)
        #expect(status.goal == WeightGoalRecord(goalKilograms: 75, startKilograms: 80, targetDay: target))
        guard case .recommendation(let recommendation) = try #require(status.plan) else {
            Issue.record("expected a recommendation, got \(String(describing: status.plan))")
            return
        }
        #expect(recommendation.recommendedKilocalories == 1000)
        #expect(recommendation.daysLeft == 77)
        #expect(status.summary == WeightGoalSummary.make(goal: try #require(status.goal), plan: try #require(status.plan), trendKilograms: status.trendKilograms))
        #expect(status.summary?.date?.day == target)
    }

    @Test func aGoalWithoutAStartUsesTheTrendWhenItWasSet() throws {
        seedSteadyWeight()
        try WeightGoal.set(goalKilograms: 75, trendKilograms: nil, targetDay: nil, timeZone: toronto, in: context)

        let goal = try #require(try load().goal)
        #expect(abs(goal.startKilograms - 80) < 0.001)
    }

    @Test func aGoalSetBeforeAnyWeighInKeepsItsDirectionOncePassed() throws {
        // Set 40 days ago with no weigh-ins, then weight falls daily from 80 to
        // 64 kg, so today's trend is below the 70 kg goal.
        let goal = try WeightGoal.set(goalKilograms: 70, trendKilograms: nil, targetDay: nil, timeZone: toronto, in: context)
        goal.createdAt = noon(today.adding(days: -40))
        for offset in 0...39 {
            WeightEntry.log(kilograms: 64 + 16 * Double(offset) / 39, at: noon(today.adding(days: -offset)), in: context)
        }

        let status = try load()
        #expect(try #require(status.trendKilograms) < 69.5)
        // The start is the trend at the first weigh-in after the goal was set
        // (80 kg), not today's trend, so passing the goal reads as reached.
        #expect(abs(try #require(status.goal).startKilograms - 80) < 0.001)
        guard case .reached = try #require(status.plan) else {
            Issue.record("expected Goal Reached, got \(String(describing: status.plan))")
            return
        }
    }

    @Test func trendsAndTheWatchSnapshotCarryTheGoal() throws {
        seedSteadyWeight()
        try seedLoggedWindow()
        let target = today.adding(days: 77)
        try WeightGoal.set(goalKilograms: 75, trendKilograms: 80, targetDay: target, timeZone: toronto, in: context)
        try context.save()

        let report = try TrendLoader.report(range: .week, today: today, firstWeekday: 1, timeZone: toronto, in: context)
        #expect(report.weight.goalKilograms == 75)

        func snapshot() throws -> WatchSnapshot {
            try WatchSnapshotStore.snapshot(
                now: noon(today), timeZone: toronto, energyUnit: .kilocalories, weightUnit: .kilograms,
                identifier: { "\($0.hashValue)" }, amountText: { "\($0)" }, in: context
            )
        }
        let withGoal = try snapshot()
        #expect(withGoal.goalKilograms == 75)
        #expect(abs(try #require(withGoal.weightToGoKilograms) - 5) < 0.001)
        #expect(withGoal.goalDate == target)
        #expect(withGoal.goalReached == false)

        try WeightGoal.clear(in: context)
        try context.save()
        let without = try snapshot()
        #expect(without.goalKilograms == nil)
        #expect(without.weightToGoKilograms == nil)
        #expect(without.goalDate == nil)
        #expect(without.goalReached == nil)
        let noGoalReport = try TrendLoader.report(range: .week, today: today, firstWeekday: 1, timeZone: toronto, in: context)
        #expect(noGoalReport.weight.goalKilograms == nil)
    }
}
