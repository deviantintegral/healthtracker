import Foundation
import Testing
@testable import HealthCore

@Suite("Weight goal planner and warnings")
struct WeightGoalPlannerTests {
    let today = LoggedDay(year: 2026, month: 12, day: 9)
    let formula = MaintenanceResult(estimate: MaintenanceEstimate(kilocaloriesPerDay: 2300, source: .formula))
    let learned = MaintenanceResult(estimate: MaintenanceEstimate(kilocaloriesPerDay: 2200, source: .learned))

    private func plan(
        goal: WeightGoalRecord, trend: Double? = 80, maintenance: MaintenanceResult? = nil,
        calorieGoal: Double? = nil, sex: BodySex = .notSet
    ) -> WeightGoalPlan {
        WeightGoalPlanner.plan(
            goal: goal, trendKilograms: trend, maintenance: maintenance ?? learned,
            calorieGoal: calorieGoal, sex: sex, today: today
        )
    }

    @Test func recommendationForLosingRoundsToTenAndCarriesMaintenance() {
        // (75 - 80) x 7700 / 100 = -385; 2200 - 385 = 1815, rounded to 1820.
        let target = today.adding(days: 100)
        let result = plan(goal: WeightGoalRecord(goalKilograms: 75, startKilograms: 80, targetDay: target))
        guard case .recommendation(let rec) = result else { Issue.record("\(result)"); return }
        #expect(rec.recommendedKilocalories == 1820)
        #expect(rec.dailyChangeKilocalories == -385)
        #expect(rec.daysLeft == 100)
        #expect(rec.weightToGoKilograms == 5)
        #expect(rec.maintenance == MaintenanceEstimate(kilocaloriesPerDay: 2200, source: .learned))
        #expect(rec.warnings.isEmpty)
        #expect(rec.gentlerTarget == nil)
        #expect(result.maintenance?.source == .learned)
        #expect(!result.targetDatePassed)
    }

    @Test func recommendationForGainingAndWarnings() {
        // (82 - 80) x 7700 / 70 = 220; 2300 + 220 = 2520.
        let gain = plan(
            goal: WeightGoalRecord(goalKilograms: 82, startKilograms: 80, targetDay: today.adding(days: 70)),
            maintenance: formula
        )
        guard case .recommendation(let up) = gain else { Issue.record("\(gain)"); return }
        #expect(up.recommendedKilocalories == 2520)
        #expect(up.dailyChangeKilocalories == 220)

        // 80 to 74 in 30 days asks for 1,540 kcal a day less: 660 kcal, below the floor and too fast.
        let hard = plan(goal: WeightGoalRecord(goalKilograms: 74, startKilograms: 80, targetDay: today.adding(days: 30)))
        guard case .recommendation(let down) = hard else { Issue.record("\(hard)"); return }
        #expect(down.recommendedKilocalories == 660)
        #expect(down.warnings.contains(.belowMinimum(kilocalories: 1200)))
        #expect(down.warnings.contains { if case .fastPace = $0 { true } else { false } })
    }

    @Test func warningRules() {
        let maintenance = MaintenanceEstimate(kilocaloriesPerDay: 2300, source: .formula)
        // Floor needs no maintenance; female and not set use 1,200, male 1,500.
        #expect(CalorieGoalWarning.warnings(forGoal: 1190, maintenance: nil, trendKilograms: nil, sex: .female)
            == [.belowMinimum(kilocalories: 1200)])
        #expect(CalorieGoalWarning.warnings(forGoal: 1200, maintenance: nil, trendKilograms: nil, sex: .notSet).isEmpty)
        #expect(CalorieGoalWarning.warnings(forGoal: 1400, maintenance: nil, trendKilograms: nil, sex: .male)
            == [.belowMinimum(kilocalories: 1500)])
        // (1900 - 2300) x 7 / 7700 = -0.36 kg a week, under 1% of 80 kg (0.8).
        #expect(CalorieGoalWarning.warnings(forGoal: 1900, maintenance: maintenance, trendKilograms: 80, sex: .female).isEmpty)
        // (1600 - 2300) x 7 / 7700 = -0.636 kg a week: fine at 80 kg (0.8), too fast at 60 kg (0.6).
        #expect(CalorieGoalWarning.warnings(forGoal: 1600, maintenance: maintenance, trendKilograms: 80, sex: .female).isEmpty)
        let fast = CalorieGoalWarning.warnings(forGoal: 1600, maintenance: maintenance, trendKilograms: 60, sex: .female)
        #expect(fast.count == 1)
        if case .fastPace(let weekly, let limit) = fast[0] {
            #expect(abs(weekly - (-0.6363636)) < 0.0001)
            #expect(abs(limit - 0.6) < 0.0001)
        } else { Issue.record("\(fast)") }
        // Gaining too fast warns the same way; without maintenance or trend there's no pace warning.
        #expect(!CalorieGoalWarning.warnings(forGoal: 3000, maintenance: maintenance, trendKilograms: 60, sex: .male).isEmpty)
        #expect(CalorieGoalWarning.warnings(forGoal: 3000, maintenance: nil, trendKilograms: 60, sex: .male).isEmpty)
    }

    @Test func projectionDateAndOutcomes() {
        let goal = WeightGoalRecord(goalKilograms: 75, startKilograms: 80)
        // 2000 vs 2300 is -300 a day; 5 x 7700 / 300 = 128.3 days, so day 129.
        let normal = plan(goal: goal, maintenance: formula, calorieGoal: 2000)
        guard case .projection(let projection) = normal else { Issue.record("\(normal)"); return }
        #expect(projection.outcome == .date(today.adding(days: 129)))
        #expect(projection.dailyChangeKilocalories == -300)
        #expect(projection.calorieGoal == 2000)
        #expect(!projection.targetDatePassed)

        func outcome(_ calories: Double) -> WeightGoalPlan.Projection.Outcome? {
            if case .projection(let p) = plan(goal: goal, maintenance: formula, calorieGoal: calories) { return p.outcome }
            return nil
        }
        #expect(outcome(2300) == .notMovingTowardsGoal)   // zero change
        #expect(outcome(2500) == .notMovingTowardsGoal)   // wrong sign
        #expect(outcome(2250) == .moreThanTwoYears)       // 5 x 7700 / 50 = 770 days

        // A gain goal projects from a surplus: 2 x 7700 / 300 = 51.3 days, so 52.
        let gain = plan(goal: WeightGoalRecord(goalKilograms: 82, startKilograms: 80), maintenance: formula, calorieGoal: 2600)
        if case .projection(let p) = gain { #expect(p.outcome == .date(today.adding(days: 52))) } else { Issue.record("\(gain)") }

        // Warnings are about today's goal.
        if case .projection(let p) = plan(goal: goal, maintenance: formula, calorieGoal: 1100) {
            #expect(p.warnings.contains(.belowMinimum(kilocalories: 1200)))
        } else { Issue.record("expected projection") }
    }

    @Test func passedTargetDateProjectsFromTodaysGoal() {
        let goal = WeightGoalRecord(goalKilograms: 75, startKilograms: 80, targetDay: today.adding(days: -3))
        let result = plan(goal: goal, maintenance: formula, calorieGoal: 2000)
        guard case .projection(let p) = result else { Issue.record("\(result)"); return }
        #expect(p.targetDatePassed)
        #expect(result.targetDatePassed)
        #expect(p.outcome == .date(today.adding(days: 129)))
        // A target of today has no days left, so it counts as passed too.
        let same = plan(goal: WeightGoalRecord(goalKilograms: 75, startKilograms: 80, targetDay: today), maintenance: formula, calorieGoal: 2000)
        #expect(same.targetDatePassed)
    }

    @Test func unavailableReasons() {
        let goal = WeightGoalRecord(goalKilograms: 75, startKilograms: 80)
        let missing = MaintenanceResult(estimate: nil, missing: [.birthDate, .height])
        #expect(plan(goal: goal, trend: nil, calorieGoal: 2000) ==
            .unavailable(.init(reason: .noTrendWeight, weightToGoKilograms: nil, targetDatePassed: false)))
        #expect(plan(goal: goal, maintenance: missing, calorieGoal: 2000) ==
            .unavailable(.init(reason: .maintenance(missing: [.birthDate, .height]), weightToGoKilograms: 5, targetDatePassed: false)))
        #expect(plan(goal: goal, calorieGoal: nil) ==
            .unavailable(.init(reason: .noCalorieGoal, weightToGoKilograms: 5, targetDatePassed: false)))
        // A recommendation needs no calorie goal.
        let dated = WeightGoalRecord(goalKilograms: 75, startKilograms: 80, targetDay: today.adding(days: 50))
        if case .recommendation = plan(goal: dated, calorieGoal: nil) {} else { Issue.record("expected recommendation") }
    }

    @Test func reachedWithinToleranceOrPassed() {
        // Within 0.5 kg.
        let near = plan(goal: WeightGoalRecord(goalKilograms: 79.6, startKilograms: 85), calorieGoal: 2000)
        guard case .reached(let reached) = near else { Issue.record("\(near)"); return }
        #expect(reached.maintenance?.kilocaloriesPerDay == 2200)
        #expect(reached.suggestedKilocalories == 2200)
        // Losing, then passing the goal is reached, not a gain goal.
        let passed = plan(goal: WeightGoalRecord(goalKilograms: 78, startKilograms: 85, targetDay: today.adding(days: 30)), trend: 76)
        if case .reached(let r) = passed { #expect(r.weightToGoKilograms == 0) } else { Issue.record("\(passed)") }
        // Gaining, then passing it.
        let gained = plan(goal: WeightGoalRecord(goalKilograms: 82, startKilograms: 75), trend: 83)
        if case .reached = gained {} else { Issue.record("\(gained)") }
        // Not yet: a gain goal still above the trend.
        let notYet = plan(goal: WeightGoalRecord(goalKilograms: 85, startKilograms: 75), trend: 80, calorieGoal: 2500)
        if case .projection = notYet {} else { Issue.record("\(notYet)") }
        // Reached needs no maintenance.
        let noMaintenance = plan(goal: WeightGoalRecord(goalKilograms: 80, startKilograms: 85),
                                 maintenance: MaintenanceResult(estimate: nil, missing: [.birthDate]))
        if case .reached(let r) = noMaintenance { #expect(r.maintenance == nil && r.suggestedKilocalories == nil) } else { Issue.record("\(noMaintenance)") }
    }

    @Test func summaryPicksTargetElseProjectedDate() {
        let target = today.adding(days: 40)
        let dated = WeightGoalRecord(goalKilograms: 75, startKilograms: 80, targetDay: target)
        let rec = WeightGoalSummary.make(goal: dated, plan: plan(goal: dated))
        #expect(rec.date == .target(target))
        #expect(rec.weightToGoKilograms == 5)
        #expect(!rec.isReached)

        let open = WeightGoalRecord(goalKilograms: 75, startKilograms: 80)
        let proj = WeightGoalSummary.make(goal: open, plan: plan(goal: open, maintenance: formula, calorieGoal: 2000))
        #expect(proj.date == .projected(today.adding(days: 129)))

        let passed = WeightGoalRecord(goalKilograms: 75, startKilograms: 80, targetDay: today.adding(days: -1))
        let after = WeightGoalSummary.make(goal: passed, plan: plan(goal: passed, maintenance: formula, calorieGoal: 2000))
        #expect(after.date == .projected(today.adding(days: 129)))

        // Unavailable still shows a future target date and the weight to go.
        let unavailable = WeightGoalSummary.make(goal: dated, plan: plan(goal: dated, maintenance: MaintenanceResult(estimate: nil, missing: [.height])))
        #expect(unavailable.date == .target(target))
        #expect(unavailable.weightToGoKilograms == 5)

        let none = WeightGoalSummary.make(goal: open, plan: plan(goal: open, maintenance: formula, calorieGoal: 2300))
        #expect(none.date == nil)

        let done = WeightGoalSummary.make(goal: open, plan: plan(goal: open, trend: 75))
        #expect(done.isReached)
        #expect(done.date == nil)
    }

    @Test func trendReportAndSnapshotCarryTheGoal() throws {
        let report = TrendReport.make(range: .week, today: today, firstWeekday: 1, days: [], weighIns: [], timeZone: .gmt, goalKilograms: 72)
        #expect(report.weight.goalKilograms == 72)
        #expect(TrendReport.make(range: .week, today: today, firstWeekday: 1, days: [], weighIns: [], timeZone: .gmt).weight.goalKilograms == nil)

        func snapshot(_ summary: WeightGoalSummary? = nil) -> WatchSnapshot {
            WatchSnapshot(
                day: today, eatenKilocalories: 0, goalKilocalories: nil, remaining: .noGoal,
                createdAt: Date(timeIntervalSince1970: 0), energyUnit: .kilocalories, weightUnit: .kilograms,
                latestWeight: nil, foods: [], weightGoal: summary
            )
        }
        let old = snapshot()
        #expect(old.goalKilograms == nil && old.goalReached == nil)
        // JSON from before the fields existed still decodes.
        var json = try #require(JSONSerialization.jsonObject(with: old.encoded()) as? [String: Any])
        for key in ["goalKilograms", "weightToGoKilograms", "goalDate", "goalReached", "goalDateIsTarget", "goalUnreachableReason", "trendKilograms"] { json.removeValue(forKey: key) }
        let decodedOld = try WatchSnapshot.decode(JSONSerialization.data(withJSONObject: json))
        #expect(decodedOld.goalKilograms == nil && decodedOld.weightToGoKilograms == nil && decodedOld.goalDate == nil && decodedOld.goalReached == nil)
        #expect(decodedOld.trendKilograms == nil)

        let target = today.adding(days: 40)
        let summary = WeightGoalSummary(
            goalKilograms: 75, weightToGoKilograms: 5, date: .target(target), isReached: false,
            startKilograms: 82, trendKilograms: 80
        )
        let new = snapshot(summary)
        let decoded = try WatchSnapshot.decode(new.encoded())
        #expect(decoded == new)
        #expect(decoded.trendKilograms == 80)
        #expect(decoded.goalKilograms == 75 && decoded.weightToGoKilograms == 5 && decoded.goalDate == target && decoded.goalReached == false)
        #expect(decoded.goalDisplayDate == .target(target) && decoded.goalUnreachable == nil)
        #expect(decodedOld.goalDisplayDate == nil && decodedOld.goalUnreachable == nil)

        let projected = snapshot(WeightGoalSummary(goalKilograms: 75, weightToGoKilograms: 5, date: .projected(target), isReached: false))
        #expect(try WatchSnapshot.decode(projected.encoded()).goalDisplayDate == .projected(target))
        for reason in [WeightGoalSummary.Unreachable.notMovingTowardsGoal, .moreThanTwoYears] {
            let none = snapshot(WeightGoalSummary(goalKilograms: 75, weightToGoKilograms: 5, date: nil, isReached: false, unreachable: reason))
            let back = try WatchSnapshot.decode(none.encoded())
            #expect(back.goalUnreachable == reason && back.goalDisplayDate == nil)
        }
    }

    @Test(arguments: [
        // (start, goal, trend, isReached, expected fraction)
        (82.0, 75.0, 79.2, false, 0.4),   // losing, part way
        (60.0, 65.0, 62.0, false, 0.4),   // gaining, part way
        (82.0, 75.0, 83.0, false, 0.0),   // moving away
        (82.0, 75.0, 74.0, true, 1.0),    // passed the goal: reached
        (82.0, 75.0, 75.4, true, 1.0),    // within tolerance: reached
        (75.0, 75.0, 75.2, false, 1.0),   // start equals goal
    ])
    func progressFraction(start: Double, goal: Double, trend: Double, isReached: Bool, expected: Double) {
        let fraction = WeightGoalSummary.progressFraction(start: start, goal: goal, trend: trend, isReached: isReached)
        #expect(abs(fraction - expected) < 0.0001)
    }

    @Test func summaryCarriesStartTrendFractionAndChange() throws {
        let open = WeightGoalRecord(goalKilograms: 75, startKilograms: 82)
        let summary = WeightGoalSummary.make(goal: open, plan: plan(goal: open, trend: 79.6), trendKilograms: 79.6)
        #expect(summary.startKilograms == 82 && summary.trendKilograms == 79.6)
        #expect(abs(try #require(summary.progressFraction) - 2.4 / 7) < 0.0001)
        #expect(abs(try #require(summary.changeKilograms) + 2.4) < 0.0001)

        let reached = WeightGoalSummary.make(goal: open, plan: plan(goal: open, trend: 74), trendKilograms: 74)
        #expect(reached.isReached && reached.progressFraction == 1)

        let noTrend = WeightGoalSummary.make(goal: open, plan: plan(goal: open, trend: nil))
        #expect(noTrend.startKilograms == 82 && noTrend.trendKilograms == nil)
        #expect(noTrend.progressFraction == nil && noTrend.changeKilograms == nil)
    }

    @Test func maintenanceRoundsToTenForDisplay() {
        #expect(MaintenanceEstimate(kilocaloriesPerDay: 2152, source: .learned).displayKilocaloriesPerDay == 2150)
        #expect(MaintenanceEstimate(kilocaloriesPerDay: 2155, source: .learned).displayKilocaloriesPerDay == 2160)
        #expect(MaintenanceEstimate.roundedToTen(1815) == 1820)
    }

    private func gentler(
        maintenance kcal: Double, trend: Double, goal: Double, days: Int, sex: BodySex = .notSet
    ) -> WeightGoalPlan.Recommendation? {
        let result = plan(
            goal: WeightGoalRecord(goalKilograms: goal, startKilograms: trend, targetDay: today.adding(days: days)),
            trend: trend, maintenance: MaintenanceResult(estimate: MaintenanceEstimate(kilocaloriesPerDay: kcal, source: .formula)),
            sex: sex)
        guard case .recommendation(let rec) = result else { Issue.record("\(result)"); return nil }
        return rec
    }

    @Test func gentlerTargetIsTheEarliestDayWithoutWarnings() {
        // Floor only: 80 to 78 kg in 60 days from 1,400 kcal is 1,140. Day 75
        // rounds to 1,190 (still under), day 76 to 1,200.
        let floor = gentler(maintenance: 1400, trend: 80, goal: 78, days: 60)
        #expect(floor?.warnings == [.belowMinimum(kilocalories: 1200)])
        #expect(floor?.gentlerTarget == .init(day: today.adding(days: 76), recommendedKilocalories: 1200))

        // Pace only, gaining: 80 to 86 kg in 30 days is 1.4 kg a week.
        let gain = gentler(maintenance: 2200, trend: 80, goal: 86, days: 30)
        #expect(gain?.recommendedKilocalories == 3740)
        #expect(gain?.gentlerTarget == .init(day: today.adding(days: 53), recommendedKilocalories: 3070))

        // Both: the pace clears later than the floor, so the pace decides.
        let both = gentler(maintenance: 2200, trend: 80, goal: 74, days: 30)
        #expect(both?.warnings.count == 2)
        #expect(both?.gentlerTarget == .init(day: today.adding(days: 53), recommendedKilocalories: 1330))

        // Male floor (1,500) needs a later day than the pace.
        let male = gentler(maintenance: 2200, trend: 80, goal: 74, days: 30, sex: .male)
        #expect(male?.gentlerTarget == .init(day: today.adding(days: 66), recommendedKilocalories: 1500))

        // Maintenance under the floor: no date clears it, so none is offered.
        let low = gentler(maintenance: 1150, trend: 60, goal: 58, days: 30)
        #expect(low?.warnings == [.belowMinimum(kilocalories: 1200)])
        #expect(low?.gentlerTarget == nil)
    }

    // MARK: - No daily goal at or below zero (issue #351)

    private func steep(maintenance kcal: Double, trend: Double = 80, goal: Double, days: Int, sex: BodySex = .notSet) -> WeightGoalPlan {
        plan(
            goal: WeightGoalRecord(goalKilograms: goal, startKilograms: trend, targetDay: today.adding(days: days)),
            trend: trend, maintenance: MaintenanceResult(estimate: MaintenanceEstimate(kilocaloriesPerDay: kcal, source: .formula)),
            sex: sex)
    }

    @Test func aDateThatNeedsLessThanZeroIsOutOfReach() {
        // The issue's case: 9.6 kg in 30 days is 2,464 kcal a day, more than
        // the 2,150 maintenance (it used to recommend -310).
        let result = steep(maintenance: 2150, trend: 79.6, goal: 70, days: 30)
        guard case .dateOutOfReach(let out) = result else { Issue.record("\(result)"); return }
        #expect(out.daysLeft == 30)
        #expect(out.targetDay == today.adding(days: 30))
        #expect(abs(out.weightToGoKilograms - 9.6) < 0.0001)
        #expect(out.maintenance.kilocaloriesPerDay == 2150)
        // The offered day carries no warning, and the day before it still does.
        guard let later = out.laterTarget else { Issue.record("no later target"); return }
        #expect(CalorieGoalWarning.warnings(
            forGoal: later.recommendedKilocalories, maintenance: out.maintenance, trendKilograms: 79.6, sex: .notSet).isEmpty)
        let dayBefore = steep(maintenance: 2150, trend: 79.6, goal: 70, days: today.days(to: later.day) - 1)
        #expect(!dayBefore.warnings.isEmpty)
        // Nothing to warn about, and the summary still shows the user's date.
        #expect(result.warnings.isEmpty)
        #expect(result.maintenance?.kilocaloriesPerDay == 2150)
        #expect(!result.targetDatePassed)
        let summary = WeightGoalSummary.make(
            goal: WeightGoalRecord(goalKilograms: 70, startKilograms: 79.6, targetDay: today.adding(days: 30)),
            plan: result, trendKilograms: 79.6)
        #expect(summary.date == .target(today.adding(days: 30)))
        #expect(!summary.isReached)
    }

    @Test func zeroAndRoundingToZeroAreOutOfReachButTenIsRecommended() {
        // 2 kg in 7 days is exactly 2,200 kcal a day.
        func result(_ maintenance: Double) -> WeightGoalPlan { steep(maintenance: maintenance, goal: 78, days: 7) }
        // Exactly zero.
        if case .dateOutOfReach = result(2200) {} else { Issue.record("\(result(2200))") }
        // 4 kcal rounds down to 0; -4 rounds to -0.
        if case .dateOutOfReach = result(2204) {} else { Issue.record("\(result(2204))") }
        if case .dateOutOfReach = result(2196) {} else { Issue.record("\(result(2196))") }
        // 5 kcal rounds up to 10: possible, so recommended with its warnings
        // (no new minimum: only the existing floor and pace warnings).
        guard case .recommendation(let rec) = result(2205) else { Issue.record("\(result(2205))"); return }
        #expect(rec.recommendedKilocalories == 10)
        #expect(rec.warnings.contains(.belowMinimum(kilocalories: 1200)))
        #expect(rec.warnings.count == 2)
        #expect(rec.gentlerTarget != nil)
    }

    /// The decision is made in kcal on the rounded value, so it's the same for
    /// a kJ user, and the smallest goal that can be recommended (10 kcal)
    /// never shows as 0 kJ.
    @Test func theSmallestRecommendationIsAboveZeroInKilojoules() {
        guard case .recommendation(let rec) = steep(maintenance: 2205, goal: 78, days: 7) else {
            Issue.record("not a recommendation"); return
        }
        for unit in EnergyUnit.allCases {
            #expect(unit.value(fromKilocalories: rec.recommendedKilocalories).rounded() > 0)
        }
        #expect(EnergyUnit.kilojoules.value(fromKilocalories: rec.recommendedKilocalories).rounded() == 42)
    }

    @Test func laterTargetFallsBackToTheFirstDayAboveZero() {
        // Maintenance under the floor never clears the floor warning, so the
        // offer is the first day with a goal above zero: 15,400 / 14 = 1,100,
        // 1,150 - 1,100 = 50 (day 13 is -35, which rounds to -30).
        let low = steep(maintenance: 1150, trend: 60, goal: 58, days: 5)
        guard case .dateOutOfReach(let out) = low else { Issue.record("\(low)"); return }
        #expect(out.laterTarget == .init(day: today.adding(days: 14), recommendedKilocalories: 50))

        // A recommendation's gentler date keeps its rule: only a day with no warnings.
        guard case .recommendation(let rec) = steep(maintenance: 1150, trend: 60, goal: 58, days: 30) else {
            Issue.record("not a recommendation"); return
        }
        #expect(rec.gentlerTarget == nil)

        // No day within two years gives a goal above zero: nothing offered.
        let none = steep(maintenance: 100, trend: 80, goal: 60, days: 30)
        guard case .dateOutOfReach(let never) = none else { Issue.record("\(none)"); return }
        #expect(never.laterTarget == nil)
    }

    @Test func gainingIsOutOfReachOnlyWithMaintenanceBelowZero() {
        guard case .recommendation(let rec) = steep(maintenance: 2200, goal: 90, days: 7) else {
            Issue.record("not a recommendation"); return
        }
        #expect(rec.recommendedKilocalories == 13_200)

        // A learned maintenance can be below zero from odd data. A later
        // date only lowers a gaining goal, so there is no date to offer.
        // 2 kg in 100 days is +154: -500 + 154 = -346.
        let odd = steep(maintenance: -500, goal: 82, days: 100)
        guard case .dateOutOfReach(let out) = odd else { Issue.record("\(odd)"); return }
        #expect(out.laterTarget == nil)
    }

    @Test func noProjectionFromAGoalAtOrBelowZero() {
        let goal = WeightGoalRecord(goalKilograms: 75, startKilograms: 80)
        for calorieGoal in [0.0, -320, -0.0] {
            let result = plan(goal: goal, maintenance: formula, calorieGoal: calorieGoal)
            #expect(result == .unavailable(.init(reason: .noCalorieGoal, weightToGoKilograms: 5, targetDatePassed: false)))
        }
        // Low but possible still projects, with its warnings.
        guard case .projection(let low) = plan(goal: goal, maintenance: formula, calorieGoal: 1) else {
            Issue.record("not a projection"); return
        }
        #expect(low.calorieGoal == 1)
        #expect(low.warnings.contains(.belowMinimum(kilocalories: 1200)))
    }

    @Test func reachedSuggestsNoGoalAtOrBelowZero() {
        let goal = WeightGoalRecord(goalKilograms: 80, startKilograms: 82)
        for kcal in [0.0, 4, -500] {
            let result = plan(goal: goal, maintenance: MaintenanceResult(estimate: MaintenanceEstimate(kilocaloriesPerDay: kcal, source: .learned)))
            guard case .reached(let reached) = result else { Issue.record("\(result)"); return }
            #expect(reached.suggestedKilocalories == nil)
        }
    }
}
