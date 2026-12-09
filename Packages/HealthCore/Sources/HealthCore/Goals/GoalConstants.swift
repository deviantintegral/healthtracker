import Foundation

/// The numbers behind weight goals, in one place. The planner, the warnings and
/// the maintenance estimate all read these, so every screen agrees.
public enum GoalConstants {
    /// Energy in one kilogram of body weight change, in kcal. The common
    /// dietary rule of thumb (about 3,500 kcal per lb, Wishnofsky 1958),
    /// rounded to 7,700 kcal per kg. It is an approximation, not a law.
    public static let kilocaloriesPerKilogram = 7_700.0

    /// Days of complete history the learned maintenance estimate looks at.
    /// Four weeks smooths out weekday and weekend differences and water-weight swings.
    public static let learningWindowDays = 28

    /// Fewest days with food logged in the window that the learned estimate
    /// accepts, so a patchy log (which understates intake) isn't mistaken for
    /// a low maintenance. Three quarters of the window.
    public static let learningMinimumLoggedDays = 21

    /// Fewest days the in-window weigh-ins must span (first to last) for the
    /// trend's change to mean something rather than noise. Half the window.
    public static let learningMinimumWeighInSpanDays = 14

    /// How recent a weigh-in before the window must be for the trend on the day
    /// before the window to count as its start. An older trend would charge a
    /// jump across a gap in weigh-ins (the smoothing catches up almost at once
    /// after a long gap) to the window's 28 days.
    public static let learningStartWeighInLookbackDays = 7

    /// Sedentary activity factor applied to Mifflin-St Jeor resting energy to
    /// get maintenance (the standard 1.2 multiplier for little exercise).
    public static let sedentaryActivityFactor = 1.2

    /// The daily calorie goal below which to warn, in kcal. The commonly
    /// cited minimum without medical supervision (for example NIH and Harvard Health).
    public static let minimumKilocaloriesDefault = 1_200.0

    /// The same floor when the profile's sex is male (commonly cited as 1,500 kcal).
    public static let minimumKilocaloriesMale = 1_500.0

    /// The fastest weekly change that doesn't warn, as a fraction of trend
    /// weight: 1% per week, a common ceiling for safe loss (and a sensible one for gain).
    public static let maximumWeeklyChangeFraction = 0.01

    /// How close the trend must be to the goal to count as reached, in kg.
    /// Day-to-day scale noise is about this size, so closer isn't meaningful.
    public static let reachedToleranceKilograms = 0.5

    /// How far ahead a projected date may be, in years. Further out than this
    /// is "not reachable" rather than a date nobody should trust.
    public static let projectionCapYears = 2

    /// Mifflin-St Jeor's constant `s` by sex (Mifflin et al., 1990): +5 male,
    /// −161 female. "Not set" is the midpoint of the two, rounded (−78).
    public static func mifflinStJeorSexOffset(_ sex: BodySex) -> Double {
        switch sex {
        case .male: 5
        case .female: -161
        case .notSet: -78
        }
    }
}
