import Foundation

/// A reason to question a daily calorie goal. Warnings never block saving;
/// the UI owns their wording.
public enum CalorieGoalWarning: Equatable, Sendable {
    /// The goal is under the minimum commonly advised without medical supervision.
    case belowMinimum(kilocalories: Double)
    /// The goal changes weight faster than 1% of body weight a week. Both
    /// values are in kg; `weeklyChangeKilograms` is negative when losing.
    case fastPace(weeklyChangeKilograms: Double, limitKilograms: Double)

    /// The floor for `sex`: 1,500 kcal for male, else 1,200.
    public static func minimumKilocalories(for sex: BodySex) -> Double {
        sex == .male ? GoalConstants.minimumKilocaloriesMale : GoalConstants.minimumKilocaloriesDefault
    }

    /// Warnings for a daily goal. The floor needs nothing else; the pace
    /// warning needs both maintenance and a trend weight. Settings' Daily Goal
    /// field and the planner both use this, so they always agree.
    public static func warnings(
        forGoal kilocalories: Double,
        maintenance: MaintenanceEstimate?,
        trendKilograms: Double?,
        sex: BodySex
    ) -> [CalorieGoalWarning] {
        var warnings: [CalorieGoalWarning] = []
        let minimum = minimumKilocalories(for: sex)
        if kilocalories < minimum {
            warnings.append(.belowMinimum(kilocalories: minimum))
        }
        if let maintenance, let trendKilograms, trendKilograms > 0 {
            let weekly = (kilocalories - maintenance.kilocaloriesPerDay) * 7 / GoalConstants.kilocaloriesPerKilogram
            let limit = trendKilograms * GoalConstants.maximumWeeklyChangeFraction
            if abs(weekly) > limit {
                warnings.append(.fastPace(weeklyChangeKilograms: weekly, limitKilograms: limit))
            }
        }
        return warnings
    }
}
