import Foundation

/// What the planner works out for a weight goal. Exactly one case; screens switch over it.
public enum WeightGoalPlan: Equatable, Sendable {
    /// A target date in the future: the daily goal that reaches it.
    case recommendation(Recommendation)
    /// A target date in the future that no daily goal above zero reaches:
    /// the change it needs is as large as maintenance, or larger.
    case dateOutOfReach(DateOutOfReach)
    /// No target date, or it has passed: where today's calorie goal leads.
    case projection(Projection)
    /// The trend is at the goal, or past it in the direction of travel.
    case reached(Reached)
    /// Something needed is missing.
    case unavailable(Unavailable)

    public struct Recommendation: Equatable, Sendable {
        public let maintenance: MaintenanceEstimate
        /// The daily goal to reach the target date, to the nearest 10 kcal.
        /// Always above zero; a date that needs less is `dateOutOfReach`.
        public let recommendedKilocalories: Double
        /// Daily change from maintenance, in kcal, before rounding. Negative when losing.
        public let dailyChangeKilocalories: Double
        public let daysLeft: Int
        public let targetDay: LoggedDay
        /// Kilograms between the trend and the goal (always positive here).
        public let weightToGoKilograms: Double
        /// Warnings about the recommended goal.
        public let warnings: [CalorieGoalWarning]
        /// A later target date whose recommendation has no warnings, offered
        /// to the user instead of a warning alone. Set only when `warnings`
        /// isn't empty; nil when no date within `GoalConstants.projectionCapYears`
        /// clears them (maintenance itself is under the floor, for example).
        public let gentlerTarget: GentlerTarget?
    }

    /// The target date needs a daily goal of zero or less (after rounding to
    /// 10 kcal), which nobody can eat. There is no number to recommend or to
    /// warn about; the screen says so and offers `laterTarget`.
    public struct DateOutOfReach: Equatable, Sendable {
        public let maintenance: MaintenanceEstimate
        public let daysLeft: Int
        public let targetDay: LoggedDay
        /// Kilograms between the trend and the goal (always positive here).
        public let weightToGoKilograms: Double
        /// The earliest later target date whose recommendation has no
        /// warnings; when no date clears them, the earliest whose
        /// recommendation is above zero. Nil when no date within
        /// `GoalConstants.projectionCapYears` gives a goal above zero.
        public let laterTarget: GentlerTarget?
    }

    /// The earliest target day that clears a recommendation's warnings (or,
    /// for `DateOutOfReach.laterTarget`, that can be reached at all), and
    /// the daily goal (to the nearest 10 kcal) it would recommend.
    public struct GentlerTarget: Equatable, Sendable {
        public let day: LoggedDay
        public let recommendedKilocalories: Double

        public init(day: LoggedDay, recommendedKilocalories: Double) {
            self.day = day
            self.recommendedKilocalories = recommendedKilocalories
        }
    }

    public struct Projection: Equatable, Sendable {
        public enum Outcome: Equatable, Sendable {
            case date(LoggedDay)
            /// The change is zero or the wrong way for the goal: no date.
            case notMovingTowardsGoal
            /// The date would be beyond `GoalConstants.projectionCapYears`.
            case moreThanTwoYears
        }

        public let maintenance: MaintenanceEstimate
        /// Today's calorie goal, which the projection uses. Always above zero.
        public let calorieGoal: Double
        /// Today's goal minus maintenance, in kcal. Negative when eating below maintenance.
        public let dailyChangeKilocalories: Double
        public let outcome: Outcome
        public let weightToGoKilograms: Double
        /// Whether the goal has a target date that is today or earlier.
        public let targetDatePassed: Bool
        /// Warnings about today's calorie goal.
        public let warnings: [CalorieGoalWarning]
    }

    public struct Reached: Equatable, Sendable {
        /// Known when maintenance could be estimated.
        public let maintenance: MaintenanceEstimate?
        /// Maintenance to the nearest 10 kcal, offered as the new daily goal.
        /// Nil when that isn't above zero.
        public let suggestedKilocalories: Double?
        /// Kilograms still between the trend and the goal; 0 once passed.
        public let weightToGoKilograms: Double
        public let targetDatePassed: Bool
    }

    public struct Unavailable: Equatable, Sendable {
        public enum Reason: Equatable, Sendable {
            /// No weigh-in yet.
            case noTrendWeight
            /// Everything missing for a maintenance estimate (`MaintenanceResult.missing`).
            case maintenance(missing: [MaintenanceMissingInput])
            /// A projection needs today's daily calorie goal: none is set, or
            /// it is zero or less, which isn't a goal to project from.
            case noCalorieGoal
        }

        public let reason: Reason
        /// Known whenever there is a trend weight.
        public let weightToGoKilograms: Double?
        public let targetDatePassed: Bool

        public init(reason: Reason, weightToGoKilograms: Double?, targetDatePassed: Bool) {
            self.reason = reason
            self.weightToGoKilograms = weightToGoKilograms
            self.targetDatePassed = targetDatePassed
        }
    }

    /// The maintenance estimate in use, where the case has one (for Settings' footnote).
    public var maintenance: MaintenanceEstimate? {
        switch self {
        case .recommendation(let value): value.maintenance
        case .dateOutOfReach(let value): value.maintenance
        case .projection(let value): value.maintenance
        case .reached(let value): value.maintenance
        case .unavailable: nil
        }
    }

    /// The warnings the case carries; none for reached and unavailable, nor
    /// for a date out of reach, which has no goal to warn about.
    public var warnings: [CalorieGoalWarning] {
        switch self {
        case .recommendation(let value): value.warnings
        case .projection(let value): value.warnings
        case .dateOutOfReach, .reached, .unavailable: []
        }
    }

    /// Kilograms from the trend to the goal; nil without a trend weight.
    public var weightToGoKilograms: Double? {
        switch self {
        case .recommendation(let value): value.weightToGoKilograms
        case .dateOutOfReach(let value): value.weightToGoKilograms
        case .projection(let value): value.weightToGoKilograms
        case .reached(let value): value.weightToGoKilograms
        case .unavailable(let value): value.weightToGoKilograms
        }
    }

    /// Whether the goal's target date is today or earlier.
    public var targetDatePassed: Bool {
        switch self {
        case .recommendation, .dateOutOfReach: false
        case .projection(let value): value.targetDatePassed
        case .reached(let value): value.targetDatePassed
        case .unavailable(let value): value.targetDatePassed
        }
    }
}

public enum WeightGoalPlanner {
    /// Works out what a weight goal means for the daily calorie goal.
    ///
    /// Order of checks: no trend weight is unavailable; a goal within 0.5 kg
    /// (or passed in the direction from `startKilograms` to the goal) is
    /// reached; then maintenance is needed. A target date after `today` gives a
    /// recommendation, or is out of reach when the goal it needs rounds to zero
    /// or less; otherwise (no date, or today or earlier) a projection from
    /// `calorieGoal`, which is unavailable without one above zero.
    ///
    /// No case ever carries a daily goal of zero or less (issue #351). Low
    /// goals above zero are still recommended, with their warnings.
    ///
    /// - Parameters:
    ///   - trendKilograms: the trend weight today, if any.
    ///   - maintenance: `MaintenanceEstimator`'s result, so the unavailable reason carries what's missing.
    ///   - calorieGoal: today's daily calorie goal, if set.
    ///   - sex: picks the calorie floor for warnings.
    public static func plan(
        goal: WeightGoalRecord,
        trendKilograms: Double?,
        maintenance: MaintenanceResult,
        calorieGoal: Double?,
        sex: BodySex,
        today: LoggedDay
    ) -> WeightGoalPlan {
        let targetPassed = goal.targetDay.map { $0 <= today } ?? false

        guard let trend = trendKilograms else {
            return .unavailable(.init(reason: .noTrendWeight, weightToGoKilograms: nil, targetDatePassed: targetPassed))
        }

        let needed = goal.goalKilograms - trend
        if let remaining = reachedDistance(goal: goal, trend: trend) {
            let suggested = maintenance.estimate.map { roundedToTen($0.kilocaloriesPerDay) }.flatMap { $0 > 0 ? $0 : nil }
            return .reached(.init(
                maintenance: maintenance.estimate, suggestedKilocalories: suggested,
                weightToGoKilograms: remaining, targetDatePassed: targetPassed
            ))
        }
        let toGo = abs(needed)

        guard let estimate = maintenance.estimate else {
            return .unavailable(.init(reason: .maintenance(missing: maintenance.missing), weightToGoKilograms: toGo, targetDatePassed: targetPassed))
        }

        if let target = goal.targetDay, !targetPassed {
            let days = today.days(to: target)
            let change = needed * GoalConstants.kilocaloriesPerKilogram / Double(days)
            let recommended = roundedToTen(estimate.kilocaloriesPerDay + change)
            // Checked on the rounded value, as shown: 4 kcal rounds to 0.
            guard recommended > 0 else {
                let later = laterTarget(
                    after: target, needed: needed, maintenance: estimate, trend: trend, sex: sex, today: today)
                return .dateOutOfReach(.init(
                    maintenance: estimate, daysLeft: days, targetDay: target,
                    weightToGoKilograms: toGo, laterTarget: later
                ))
            }
            let warnings = CalorieGoalWarning.warnings(
                forGoal: recommended, maintenance: estimate, trendKilograms: trend, sex: sex)
            let gentler = warnings.isEmpty ? nil : laterTarget(
                after: target, needed: needed, maintenance: estimate, trend: trend, sex: sex, today: today,
                orFirstAboveZero: false)
            return .recommendation(.init(
                maintenance: estimate, recommendedKilocalories: recommended, dailyChangeKilocalories: change,
                daysLeft: days, targetDay: target, weightToGoKilograms: toGo,
                warnings: warnings, gentlerTarget: gentler
            ))
        }

        guard let calorieGoal, calorieGoal > 0 else {
            return .unavailable(.init(reason: .noCalorieGoal, weightToGoKilograms: toGo, targetDatePassed: targetPassed))
        }
        let change = calorieGoal - estimate.kilocaloriesPerDay
        let outcome: WeightGoalPlan.Projection.Outcome
        if change == 0 || (change < 0) != (needed < 0) {
            outcome = .notMovingTowardsGoal
        } else {
            let days = (needed * GoalConstants.kilocaloriesPerKilogram / change).rounded(.up)
            outcome = days > Double(GoalConstants.projectionCapYears * 365)
                ? .moreThanTwoYears
                : .date(today.adding(days: max(Int(days), 1)))
        }
        return .projection(.init(
            maintenance: estimate, calorieGoal: calorieGoal, dailyChangeKilocalories: change, outcome: outcome,
            weightToGoKilograms: toGo, targetDatePassed: targetPassed,
            warnings: CalorieGoalWarning.warnings(forGoal: calorieGoal, maintenance: estimate, trendKilograms: trend, sex: sex)
        ))
    }

    /// The earliest day after `target`, up to `GoalConstants.projectionCapYears`
    /// from today, whose rounded recommendation carries no warning. Checked day
    /// by day on the rounded value (as the recommendation itself is), so
    /// rounding to 10 kcal can never offer a date that still warns.
    ///
    /// With `orFirstAboveZero`, when no day clears the warnings (maintenance
    /// itself is under the floor, for example), the earliest day whose
    /// rounded recommendation is above zero. Never a day with a goal of zero
    /// or less.
    private static func laterTarget(
        after target: LoggedDay, needed: Double, maintenance: MaintenanceEstimate,
        trend: Double, sex: BodySex, today: LoggedDay, orFirstAboveZero: Bool = true
    ) -> WeightGoalPlan.GentlerTarget? {
        let firstDays = today.days(to: target) + 1
        let lastDays = GoalConstants.projectionCapYears * 365
        guard firstDays <= lastDays else { return nil }
        var firstAboveZero: WeightGoalPlan.GentlerTarget?
        for days in firstDays...lastDays {
            let change = needed * GoalConstants.kilocaloriesPerKilogram / Double(days)
            let recommended = roundedToTen(maintenance.kilocaloriesPerDay + change)
            guard recommended > 0 else { continue }
            let candidate = WeightGoalPlan.GentlerTarget(day: today.adding(days: days), recommendedKilocalories: recommended)
            let warnings = CalorieGoalWarning.warnings(
                forGoal: recommended, maintenance: maintenance, trendKilograms: trend, sex: sex)
            if warnings.isEmpty { return candidate }
            if firstAboveZero == nil { firstAboveZero = candidate }
        }
        return orFirstAboveZero ? firstAboveZero : nil
    }

    /// The distance left when the goal counts as reached (0 once passed), else nil.
    /// The direction comes from the start weight, so passing the goal never flips it.
    private static func reachedDistance(goal: WeightGoalRecord, trend: Double) -> Double? {
        let distance = abs(goal.goalKilograms - trend)
        if distance <= GoalConstants.reachedToleranceKilograms { return distance }
        if goal.goalKilograms < goal.startKilograms, trend < goal.goalKilograms { return 0 }
        if goal.goalKilograms > goal.startKilograms, trend > goal.goalKilograms { return 0 }
        return nil
    }

    private static func roundedToTen(_ kilocalories: Double) -> Double {
        MaintenanceEstimate.roundedToTen(kilocalories)
    }
}

extension MaintenanceEstimate {
    /// Kilocalories to the nearest 10, as the planner rounds goals: an
    /// estimate shown to the single calorie claims more precision than it has.
    public static func roundedToTen(_ kilocalories: Double) -> Double {
        (kilocalories / 10).rounded() * 10
    }

    /// The estimate as screens show it, to the nearest 10 kcal. The planner
    /// keeps using the unrounded `kilocaloriesPerDay`.
    public var displayKilocaloriesPerDay: Double {
        Self.roundedToTen(kilocaloriesPerDay)
    }
}

/// The goal as every screen and the watch show it, so they all agree.
public struct WeightGoalSummary: Equatable, Sendable {
    /// The date to show: the target date, else the projected one.
    public enum DisplayDate: Equatable, Sendable {
        case target(LoggedDay)
        case projected(LoggedDay)

        public var day: LoggedDay {
            switch self {
            case .target(let day), .projected(let day): day
            }
        }
    }

    /// Why a projection has no date.
    public enum Unreachable: Equatable, Sendable {
        case notMovingTowardsGoal
        case moreThanTwoYears
    }

    public let goalKilograms: Double
    /// Kilograms from the trend to the goal; nil without a trend weight.
    public let weightToGoKilograms: Double?
    public let date: DisplayDate?
    public let isReached: Bool
    /// Set when today's calorie goal gives no projected date.
    public let unreachable: Unreachable?
    /// The trend weight when the goal was set, which gives its direction;
    /// `nil` only for summaries built without it.
    public let startKilograms: Double?
    /// The trend weight progress is measured from; `nil` before the first weigh-in.
    public let trendKilograms: Double?
    /// How far the trend has come from the start weight to the goal, 0…1:
    /// 0 at the start or when moving away, 1 once reached. `nil` without a
    /// trend or a start weight.
    public let progressFraction: Double?
    /// The trend minus the start weight (negative when it went down); `nil`
    /// without a trend or a start weight.
    public let changeKilograms: Double?

    public init(
        goalKilograms: Double, weightToGoKilograms: Double?, date: DisplayDate?,
        isReached: Bool, unreachable: Unreachable? = nil,
        startKilograms: Double? = nil, trendKilograms: Double? = nil
    ) {
        self.goalKilograms = goalKilograms
        self.weightToGoKilograms = weightToGoKilograms
        self.date = date
        self.isReached = isReached
        self.unreachable = unreachable
        self.startKilograms = startKilograms
        self.trendKilograms = trendKilograms
        if let startKilograms, let trendKilograms {
            progressFraction = Self.progressFraction(
                start: startKilograms, goal: goalKilograms, trend: trendKilograms, isReached: isReached
            )
            changeKilograms = trendKilograms - startKilograms
        } else {
            progressFraction = nil
            changeKilograms = nil
        }
    }

    /// The share of the start-to-goal distance the trend has covered,
    /// clamped to 0…1. Exactly 1 when reached or when the start is the
    /// goal. Direction comes from the start weight, as the planner's does.
    public static func progressFraction(start: Double, goal: Double, trend: Double, isReached: Bool) -> Double {
        if isReached { return 1 }
        let total = goal - start
        guard total != 0 else { return 1 }
        return min(max((trend - start) / total, 0), 1)
    }

    /// The target day if it's still ahead, else the projected day (none when
    /// reached or when the projection has no date). `trendKilograms` is the
    /// trend the plan was made from.
    public static func make(goal: WeightGoalRecord, plan: WeightGoalPlan, trendKilograms: Double? = nil) -> WeightGoalSummary {
        var date: DisplayDate?
        var unreachable: Unreachable?
        var isReached = false
        if case .reached = plan { isReached = true }
        if !isReached {
            if let target = goal.targetDay, !plan.targetDatePassed {
                date = .target(target)
            } else if case .projection(let projection) = plan {
                switch projection.outcome {
                case .date(let day): date = .projected(day)
                case .notMovingTowardsGoal: unreachable = .notMovingTowardsGoal
                case .moreThanTwoYears: unreachable = .moreThanTwoYears
                }
            }
        }
        return WeightGoalSummary(
            goalKilograms: goal.goalKilograms, weightToGoKilograms: plan.weightToGoKilograms,
            date: date, isReached: isReached, unreachable: unreachable,
            startKilograms: goal.startKilograms, trendKilograms: trendKilograms
        )
    }
}
