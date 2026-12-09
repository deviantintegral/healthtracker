import Foundation

/// The weight goal's progress as one line, shared by Weight, Trends, Today and
/// the Apple Watch so they all word it the same way.
///
/// Compact: "2.4 kg to go · by Mar 12" (the target date), "2.4 kg to go ·
/// Projected Mar 12", or "Goal Reached". A date in another year than today
/// shows it ("Mar 12, 2027").
public enum WeightGoalText {
    public enum Style: Sendable {
        /// Short, for rows and the watch.
        case compact
        /// A sentence a voice reads well: words, no "·".
        case spoken
    }

    /// The goal weight in the user's unit, for example "70.0 kg".
    public static func goal(_ kilograms: Double, unit: SiriAnswers.WeightUnit, locale: Locale = .current) -> String {
        WatchWeightPicker.text(WatchWeightPicker.displayValue(kilograms: kilograms, unit: unit), unit: unit, locale: locale)
    }

    /// The progress line for a summary.
    public static func progress(
        _ summary: WeightGoalSummary,
        unit: SiriAnswers.WeightUnit,
        today: LoggedDay,
        style: Style = .compact,
        timeZone: TimeZone = .current,
        locale: Locale = .current
    ) -> String? {
        progress(
            weightToGoKilograms: summary.weightToGoKilograms, date: summary.date,
            isReached: summary.isReached, unreachable: summary.unreachable,
            unit: unit, today: today, style: style, timeZone: timeZone, locale: locale
        )
    }

    /// The progress line from the plain values the watch's snapshot carries.
    /// `nil` when the goal isn't reached and the distance isn't known.
    public static func progress(
        weightToGoKilograms: Double?,
        date: WeightGoalSummary.DisplayDate?,
        isReached: Bool,
        unreachable: WeightGoalSummary.Unreachable? = nil,
        unit: SiriAnswers.WeightUnit,
        today: LoggedDay,
        style: Style = .compact,
        timeZone: TimeZone = .current,
        locale: Locale = .current
    ) -> String? {
        let spoken = style == .spoken
        if isReached { return spoken ? "Goal reached" : "Goal Reached" }
        guard let weightToGo = weightToGoKilograms else { return nil }

        let amount = WatchWeightPicker.displayValue(kilograms: abs(weightToGo), unit: unit)
        let number = WatchWeightPicker.rounded(amount).formatted(.number.precision(.fractionLength(1)).locale(locale))
        let unitText = spoken ? spokenUnit(unit) : WatchWeightPicker.symbol(unit)
        let distance = "\(number) \(unitText) to go"

        let detail: String?
        switch (date, unreachable) {
        case (.target(let day)?, _):
            detail = "by " + dayText(day, today: today, spoken: spoken, timeZone: timeZone, locale: locale)
        case (.projected(let day)?, _):
            let text = dayText(day, today: today, spoken: spoken, timeZone: timeZone, locale: locale)
            detail = spoken ? "projected \(text)" : "Projected \(text)"
        case (nil, .notMovingTowardsGoal?):
            detail = spoken ? "no projected date" : "No projected date"
        case (nil, .moreThanTwoYears?):
            detail = spoken ? "over 2 years away" : "Over 2 years away"
        case (nil, nil):
            detail = nil
        }
        guard let detail else { return distance }
        return spoken ? "\(distance), \(detail)" : "\(distance) · \(detail)"
    }

    private static func spokenUnit(_ unit: SiriAnswers.WeightUnit) -> String {
        switch unit {
        case .kilograms: "kilograms"
        case .pounds: "pounds"
        }
    }

    private static func dayText(_ day: LoggedDay, today: LoggedDay, spoken: Bool, timeZone: TimeZone, locale: Locale) -> String {
        var style = Date.FormatStyle(locale: locale, timeZone: timeZone)
        style = spoken ? style.month(.wide).day() : style.month(.abbreviated).day()
        // Year only when it differs from today's.
        if day.year != today.year { style = style.year() }
        return day.start(in: timeZone).formatted(style)
    }
}
