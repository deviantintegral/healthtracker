import Foundation

/// Where a maintenance estimate came from.
public enum MaintenanceSource: Equatable, Sendable {
    /// Learned from logged food, Active Energy and the weight trend.
    case learned
    /// Mifflin-St Jeor resting energy times the sedentary activity factor.
    case formula
}

/// Base maintenance: the calories per day that hold weight steady.
public struct MaintenanceEstimate: Equatable, Sendable {
    public let kilocaloriesPerDay: Double
    public let source: MaintenanceSource

    public init(kilocaloriesPerDay: Double, source: MaintenanceSource) {
        self.kilocaloriesPerDay = kilocaloriesPerDay
        self.source = source
    }
}

/// An input a maintenance estimate could not do without.
public enum MaintenanceMissingInput: Equatable, Hashable, Sendable {
    case birthDate
    case height
    /// No weigh-in on or before today.
    case trendWeight
    /// The learned estimate's data requirements (logged days, weigh-in span) aren't met.
    case tooLittleData
}

/// A maintenance estimate, or why there isn't one.
public struct MaintenanceResult: Equatable, Sendable {
    public let estimate: MaintenanceEstimate?
    /// Empty when `estimate` exists; otherwise everything that is missing.
    public let missing: [MaintenanceMissingInput]

    public init(estimate: MaintenanceEstimate?, missing: [MaintenanceMissingInput] = []) {
        self.estimate = estimate
        self.missing = missing
    }
}

public enum MaintenanceEstimator {
    /// Estimates maintenance, preferring what was learned from the data.
    ///
    /// **Window.** The 28 complete days before `today` (`today − 28 … today − 1`).
    ///
    /// **Learned.** Applies when at least 21 window days have food logged (a day
    /// counts when its `foodKilocalories` entry is greater than 0) and the weigh-in
    /// days inside the window span at least 14 days (last such day minus first).
    /// Maintenance is the mean of (food − Active Energy) over the logged days (a
    /// day with no Active Energy entry counts as 0), minus the trend's change
    /// × 7,700 ÷ the days it spans. The trend change runs from the trend on
    /// `today − 29` (the end of the day before the window) to the trend on
    /// `today − 1`, a span of 28 days. Without a weigh-in in the 7 days up to
    /// `today − 29` it starts at the first weigh-in day in the window instead, and
    /// the span is the days from there, so a gap in weigh-ins isn't counted as
    /// change inside the window. The trend is `WeightSeries`' own smoothing over all
    /// weigh-ins.
    ///
    /// **Formula.** `(10 × kg + 6.25 × cm − 5 × age + s) × 1.2`, from the trend
    /// weight on `today` and the age on `today`. Needs a birth date, a height and a
    /// weigh-in; sex is optional (`BodySex.notSet`).
    ///
    /// - Parameters:
    ///   - foodKilocalories: Total food energy per day, as computed from the log.
    ///   - activeKilocalories: Active Energy per day, where a record exists.
    public static func estimate(
        foodKilocalories: [LoggedDay: Double],
        activeKilocalories: [LoggedDay: Double],
        weighIns: [WeighIn],
        profile: BodyProfile,
        today: LoggedDay,
        timeZone: TimeZone
    ) -> MaintenanceResult {
        let series = WeightSeries.make(buckets: [], weighIns: weighIns, today: today, timeZone: timeZone)
        if let learned = learned(food: foodKilocalories, active: activeKilocalories, series: series, today: today) {
            return MaintenanceResult(estimate: learned)
        }

        let trend = series.trendKilograms(on: today)
        let age = profile.birthDate.map { Self.age(born: $0, on: today, timeZone: timeZone) }
        if let trend, let age, let height = profile.heightCentimetres {
            let resting = 10 * trend + 6.25 * height - 5 * Double(age) + GoalConstants.mifflinStJeorSexOffset(profile.sex)
            return MaintenanceResult(estimate: MaintenanceEstimate(
                kilocaloriesPerDay: resting * GoalConstants.sedentaryActivityFactor, source: .formula
            ))
        }

        var missing: [MaintenanceMissingInput] = []
        if age == nil { missing.append(.birthDate) }
        if profile.heightCentimetres == nil { missing.append(.height) }
        if trend == nil { missing.append(.trendWeight) }
        // The learned estimate didn't apply either, or we'd have returned it.
        missing.append(.tooLittleData)
        return MaintenanceResult(estimate: nil, missing: missing)
    }

    /// Full years from `birthDate` to `day` in `timeZone`.
    public static func age(born birthDate: Date, on day: LoggedDay, timeZone: TimeZone) -> Int {
        let birth = LoggedDay(date: birthDate, timeZone: timeZone)
        let years = day.year - birth.year
        return (day.month, day.day) < (birth.month, birth.day) ? years - 1 : years
    }

    private static func learned(
        food: [LoggedDay: Double],
        active: [LoggedDay: Double],
        series: WeightSeries,
        today: LoggedDay
    ) -> MaintenanceEstimate? {
        let windowStart = today.adding(days: -GoalConstants.learningWindowDays)
        let windowEnd = today.adding(days: -1)

        let loggedDays = food.filter { $0.key >= windowStart && $0.key <= windowEnd && $0.value > 0 }
        guard loggedDays.count >= GoalConstants.learningMinimumLoggedDays else { return nil }

        let weighInDays = series.weighInDays(from: windowStart, through: windowEnd)
        guard let first = weighInDays.first, let last = weighInDays.last,
              first.days(to: last) >= GoalConstants.learningMinimumWeighInSpanDays,
              let endTrend = series.trendKilograms(on: windowEnd) else { return nil }

        let beforeWindow = windowStart.adding(days: -1)
        let startDay: LoggedDay
        let startTrend: Double
        let recentBeforeWindow = !series.weighInDays(
            from: beforeWindow.adding(days: 1 - GoalConstants.learningStartWeighInLookbackDays), through: beforeWindow
        ).isEmpty
        if recentBeforeWindow, let earlier = series.trendKilograms(on: beforeWindow) {
            startDay = beforeWindow
            startTrend = earlier
        } else if let value = series.trendKilograms(on: first) {
            startDay = first
            startTrend = value
        } else {
            return nil
        }

        let spanDays = startDay.days(to: windowEnd)
        guard spanDays > 0 else { return nil }

        let meanNet = loggedDays.map { $0.value - (active[$0.key] ?? 0) }.reduce(0, +) / Double(loggedDays.count)
        let trendChange = endTrend - startTrend
        let maintenance = meanNet - trendChange * GoalConstants.kilocaloriesPerKilogram / Double(spanDays)
        return MaintenanceEstimate(kilocaloriesPerDay: maintenance, source: .learned)
    }
}
