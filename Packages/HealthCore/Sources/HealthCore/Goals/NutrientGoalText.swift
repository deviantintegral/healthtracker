import Foundation

/// The words for nutrient goals, so My Goals, Today and its inspector say the
/// same thing. Nothing says "left" or "to go": a row can be a past day's.
///
/// A row reads "84 g of 120 g" over "36 g under goal". An incomplete total is
/// marked "≥" and is never called under its limit.
public enum NutrientGoalText {
    /// "Protein Goal", "Sodium Limit".
    public static func name(_ nutrient: Nutrient) -> String {
        "\(nutrient.name) \(isLimit(nutrient) ? "Limit" : "Goal")"
    }

    public static func setAction(_ nutrient: Nutrient) -> String { "Set \(name(nutrient))" }

    public static func clearAction(_ nutrient: Nutrient) -> String { "Clear \(name(nutrient))" }

    public static func clearedMessage(_ nutrient: Nutrient) -> String { "Cleared \(name(nutrient))" }

    /// A history row for the day a goal was cleared.
    public static func none(_ nutrient: Nutrient) -> String {
        isLimit(nutrient) ? "No limit" : "No goal"
    }

    /// The total against the goal: "84 g of 120 g", "≥ 1,800 mg of
    /// 2,300 mg" or "Not listed".
    public static func amount(_ progress: NutrientGoalProgress, locale: Locale = .current) -> String {
        guard let total = progress.total else { return "Not listed" }
        let value = shown(total, progress.nutrient, locale: locale)
        let goal = shown(progress.goal, progress.nutrient, locale: locale)
        return "\(progress.isIncomplete ? "≥ " : "")\(value) of \(goal)"
    }

    /// The line under the bar.
    public static func state(_ progress: NutrientGoalProgress, locale: Locale = .current) -> String {
        line(progress) { shown($0, progress.nutrient, locale: locale) }
    }

    /// The whole row as a voice reads it well: "Protein. 84 grams of 120
    /// grams. 36 grams under goal." One string, for the accessibility label:
    /// a Mac group element exposes no value.
    public static func spoken(_ progress: NutrientGoalProgress, locale: Locale = .current) -> String {
        let value = { spokenAmount($0, progress.nutrient, locale: locale) }
        let amount: String
        if let total = progress.total {
            let prefix = progress.isIncomplete ? "At least " : ""
            amount = "\(prefix)\(value(total)) of \(value(progress.goal))"
        } else {
            amount = "Not listed"
        }
        var state = line(progress, value: value)
        // A sentence here, not a title.
        if progress.state == .goalReached { state = "Goal reached" }
        return "\(progress.nutrient.name). \(amount). \(state)."
    }

    private static func line(_ progress: NutrientGoalProgress, value: (Double) -> String) -> String {
        switch progress.state {
        case .underGoal(let difference): "\(value(difference)) under goal"
        case .goalReached: "Goal Reached"
        case .underLimit(let difference): "\(value(difference)) under limit"
        case .atLimit: "At limit"
        case .overLimit(let difference, atLeast: false): "\(value(difference)) over limit"
        case .overLimit(let difference, atLeast: true): "At least \(value(difference)) over limit"
        case .unsettled: "May be higher: some foods don’t list it"
        case .notListed:
            "\(progress.kind == .limit ? "Limit" : "Goal") \(value(progress.goal)). None of the foods list it"
        }
    }

    private static func isLimit(_ nutrient: Nutrient) -> Bool {
        NutrientGoalRule.kind(for: nutrient) == .limit
    }

    private static func shown(_ amount: Double, _ nutrient: Nutrient, locale: Locale) -> String {
        nutrient.format(NutrientGoalProgress.rounded(amount), locale: locale)
    }

    private static func spokenAmount(_ amount: Double, _ nutrient: Nutrient, locale: Locale) -> String {
        let rounded = NutrientGoalProgress.rounded(amount)
        let number = rounded.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
        let unit = switch nutrient.unit {
        case .kilocalories: "calorie"
        case .grams: "gram"
        case .milligrams: "milligram"
        case .micrograms: "microgram"
        }
        return "\(number) \(unit)\(rounded == 1 ? "" : "s")"
    }
}
