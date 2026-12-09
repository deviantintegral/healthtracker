import Foundation
import Testing
import HealthCore

struct MaintenanceEstimatorTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let today = LoggedDay(year: 2026, month: 12, day: 9)

    private func weighIn(_ daysAgo: Int, _ kilograms: Double) -> WeighIn {
        WeighIn(date: today.adding(days: -daysAgo).start(in: toronto).addingTimeInterval(7 * 3600), kilograms: kilograms)
    }

    /// The same value for `days` days, starting `from` days before today.
    private func daily(_ value: Double, days: Int = 28, from: Int = 1) -> [LoggedDay: Double] {
        Dictionary(uniqueKeysWithValues: (from..<(from + days)).map { (today.adding(days: -$0), value) })
    }

    private func estimate(
        food: [LoggedDay: Double] = [:],
        activity: [LoggedDay: Double] = [:],
        weighIns: [WeighIn] = [],
        profile: BodyProfile = BodyProfile()
    ) -> MaintenanceResult {
        MaintenanceEstimator.estimate(
            foodKilocalories: food, activeKilocalories: activity, weighIns: weighIns,
            profile: profile, today: today, timeZone: toronto
        )
    }

    /// 35 on 9 December 2026, 165 cm.
    private var woman: BodyProfile {
        BodyProfile(birthDate: LoggedDay(year: 1991, month: 12, day: 9).start(in: toronto), sex: .female, heightCentimetres: 165)
    }

    private func kilocalories(_ result: MaintenanceResult) -> Double {
        result.estimate?.kilocaloriesPerDay ?? .nan
    }

    // The final weigh-in w with 80 + (1 − 0.9^14) × (w − 80) = 79 (weigh-ins of 80 on days −29 and −15), so the trend falls exactly
    // 1 kg between day −29 and day −1 (computed by script).
    private let fallingWeight = 78.70337343086254

    @Test func formulaUsesMifflinStJeorTimesActivityFactor() {
        // (10 × 70 + 6.25 × 165 − 5 × 35 − 161) × 1.2 = 1674.3 (script).
        let result = estimate(weighIns: [weighIn(0, 70)], profile: woman)
        #expect(result.estimate?.source == .formula)
        #expect(abs(kilocalories(result) - 1674.3) < 0.001)

        // Male is +5 and not set −78, against female −161: 166 and 83 more, times 1.2.
        var male = woman
        male.sex = .male
        var unset = woman
        unset.sex = .notSet
        #expect(abs(kilocalories(estimate(weighIns: [weighIn(0, 70)], profile: male)) - (1674.3 + 166 * 1.2)) < 0.001)
        #expect(abs(kilocalories(estimate(weighIns: [weighIn(0, 70)], profile: unset)) - (1674.3 + 83 * 1.2)) < 0.001)

        // The day before the birthday she is still 34: 5 × 1.2 more.
        var almost = woman
        almost.birthDate = LoggedDay(year: 1991, month: 12, day: 10).start(in: toronto)
        #expect(abs(kilocalories(estimate(weighIns: [weighIn(0, 70)], profile: almost)) - (1674.3 + 5 * 1.2)) < 0.001)
    }

    @Test func learnedEstimateIsFoodMinusActivityMinusTrendChange() {
        // Mean 2000 − 300 = 1700; the trend falls 1 kg over 28 days: 1 × 7700 / 28 = 275 more.
        let result = estimate(
            food: daily(2000), activity: daily(300),
            weighIns: [weighIn(29, 80), weighIn(15, 80), weighIn(1, fallingWeight)], profile: woman
        )
        #expect(result.estimate?.source == .learned)
        #expect(abs(kilocalories(result) - 1975) < 0.001)
    }

    @Test func missingActivityCountsAsZeroAndUnloggedDaysAreSkipped() {
        // 21 logged days of 2000 and no Active Energy; 7 days with nothing logged; flat trend.
        let result = estimate(
            food: daily(2000, days: 21, from: 8),
            weighIns: [weighIn(29, 80), weighIn(15, 80), weighIn(1, 80)], profile: woman
        )
        #expect(result.estimate?.source == .learned)
        #expect(abs(kilocalories(result) - 2000) < 0.001)
    }

    @Test func tooFewLoggedDaysFallsBackToFormula() {
        let weighIns = [weighIn(29, 80), weighIn(1, 79)]
        let result = estimate(food: daily(2000, days: 20), activity: daily(300), weighIns: weighIns, profile: woman)
        #expect(result.estimate?.source == .formula)
        // The formula uses today's trend weight, not 80.
        let trend = WeightSeries.make(buckets: [], weighIns: weighIns, today: today, timeZone: toronto).trendKilograms(on: today)!
        #expect(abs(kilocalories(result) - (10 * trend + 6.25 * 165 - 5 * 35 - 161) * 1.2) < 0.001)

        // Today and days older than the 28-day window don't count.
        var food = daily(2000, days: 20)
        for offset in [0, 29, 30, 31, 32] { food[today.adding(days: -offset)] = 2000 }
        #expect(estimate(food: food, weighIns: weighIns, profile: woman).estimate?.source == .formula)
    }

    @Test func weighInsSpanningUnderFourteenDaysFallBack() {
        let food = daily(2000)
        // Inside the window the weigh-ins are 13 days apart; the one 40 days ago doesn't count.
        let short = estimate(food: food, weighIns: [weighIn(40, 80), weighIn(14, 80), weighIn(1, 79)], profile: woman)
        #expect(short.estimate?.source == .formula)
        // 14 days apart is enough.
        #expect(estimate(food: food, weighIns: [weighIn(15, 80), weighIn(1, 80)], profile: woman).estimate?.source == .learned)
        // One weigh-in spans nothing.
        #expect(estimate(food: food, weighIns: [weighIn(5, 80)], profile: woman).estimate?.source == .formula)
    }

    @Test func learnedEstimateNeedsNoProfileAndStartsAtTheFirstWeighInWhenHistoryIsShort() {
        // No weigh-in before the window: the trend change runs from day −20 to day −1.
        let result = estimate(food: daily(2000), weighIns: [weighIn(20, 80), weighIn(1, 80)])
        #expect(result.estimate?.source == .learned)
        #expect(abs(kilocalories(result) - 2000) < 0.001)
    }

    @Test func aGapInWeighInsBeforeTheWindowIsNotCountedAsChange() {
        // One old weigh-in of 90 kg, then 80 kg daily from day −20: the trend jumps
        // across the gap, but the window's own weight is steady.
        let weighIns = [weighIn(400, 90)] + (1...20).map { weighIn($0, 80) }
        let result = estimate(food: daily(2200), weighIns: weighIns)
        #expect(result.estimate?.source == .learned)
        #expect(abs(kilocalories(result) - 2200) < 1)
    }

    @Test func unavailableListsWhatIsMissing() {
        let none = estimate()
        #expect(none.estimate == nil)
        #expect(Set(none.missing) == [.birthDate, .height, .trendWeight, .tooLittleData])

        // A weight but no profile and no logged data. Sex is never required.
        #expect(Set(estimate(weighIns: [weighIn(0, 70)]).missing) == [.birthDate, .height, .tooLittleData])

        var noHeight = woman
        noHeight.heightCentimetres = nil
        #expect(Set(estimate(weighIns: [weighIn(0, 70)], profile: noHeight).missing) == [.height, .tooLittleData])

        // Plenty of food, one weigh-in: the learned estimate needs 14 days of weigh-ins.
        let oneWeighIn = estimate(food: daily(2000), weighIns: [weighIn(3, 80)])
        #expect(oneWeighIn.estimate == nil)
        #expect(Set(oneWeighIn.missing) == [.birthDate, .height, .tooLittleData])

        // An available estimate lists nothing.
        #expect(estimate(weighIns: [weighIn(0, 70)], profile: woman).missing.isEmpty)
    }
}
