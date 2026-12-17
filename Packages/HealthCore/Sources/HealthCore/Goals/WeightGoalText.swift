import Foundation

/// The weight goal's progress as one line, shared by Weight, Trends, Today and
/// the Apple Watch so they all word it the same way.
///
/// Compact: "2.4 kg to go · by Mar 12" (the target date), "2.4 kg to go ·
/// Projected Mar 12", or "Goal Reached". A date in another year than today
/// shows it ("Mar 12, 2027"). Progress is measured from the trend weight, so
/// the line names it first when known: "Trend 79.6 kg · 4.6 kg to go · by
/// Mar 12", "Goal Reached · Trend 75.2 kg".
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

    /// The progress line for a summary. `includesTrend: false` leaves the
    /// trend weight out, for a screen that shows it as its own figure.
    public static func progress(
        _ summary: WeightGoalSummary,
        unit: SiriAnswers.WeightUnit,
        today: LoggedDay,
        style: Style = .compact,
        includesTrend: Bool = true,
        timeZone: TimeZone = .current,
        locale: Locale = .current
    ) -> String? {
        progress(
            weightToGoKilograms: summary.weightToGoKilograms, date: summary.date,
            isReached: summary.isReached, unreachable: summary.unreachable,
            trendKilograms: includesTrend ? summary.trendKilograms : nil,
            unit: unit, today: today, style: style, timeZone: timeZone, locale: locale
        )
    }

    /// The progress line from the plain values the watch's snapshot carries.
    /// `nil` when the goal isn't reached and the distance isn't known. With
    /// `trendKilograms`, the line names the trend weight.
    public static func progress(
        weightToGoKilograms: Double?,
        date: WeightGoalSummary.DisplayDate?,
        isReached: Bool,
        unreachable: WeightGoalSummary.Unreachable? = nil,
        trendKilograms: Double? = nil,
        unit: SiriAnswers.WeightUnit,
        today: LoggedDay,
        style: Style = .compact,
        timeZone: TimeZone = .current,
        locale: Locale = .current
    ) -> String? {
        let spoken = style == .spoken
        let trend = trendKilograms.map { weight($0, unit: unit, spoken: spoken, locale: locale) }
        if isReached {
            guard let trend else { return spoken ? "Goal reached" : "Goal Reached" }
            return spoken ? "Goal reached, trend weight \(trend)" : "Goal Reached · Trend \(trend)"
        }
        guard let weightToGo = weightToGoKilograms else { return nil }

        let distanceOnly = "\(weight(abs(weightToGo), unit: unit, spoken: spoken, locale: locale)) to go"
        let distance: String
        switch (trend, spoken) {
        case (let trend?, true): distance = "Trend weight \(trend), \(distanceOnly)"
        case (let trend?, false): distance = "Trend \(trend) · \(distanceOnly)"
        case (nil, _): distance = distanceOnly
        }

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

    /// How the trend weight moved since the goal was set: "Down 2.4 kg from
    /// 82.0 kg", "Up 0.8 kg from 82.0 kg", or "No change from 82.0 kg". The
    /// change is the difference of the two weights as displayed, so it always
    /// agrees with them. `nil` without a trend or a start weight.
    public static func change(
        _ summary: WeightGoalSummary,
        unit: SiriAnswers.WeightUnit,
        style: Style = .compact,
        locale: Locale = .current
    ) -> String? {
        guard let start = summary.startKilograms, let trend = summary.trendKilograms else { return nil }
        return change(fromKilograms: start, toKilograms: trend, unit: unit, style: style, locale: locale)
    }

    /// The change line from plain values.
    public static func change(
        fromKilograms start: Double,
        toKilograms trend: Double,
        unit: SiriAnswers.WeightUnit,
        style: Style = .compact,
        locale: Locale = .current
    ) -> String {
        let spoken = style == .spoken
        let shownStart = WatchWeightPicker.rounded(WatchWeightPicker.displayValue(kilograms: start, unit: unit))
        let shownTrend = WatchWeightPicker.rounded(WatchWeightPicker.displayValue(kilograms: trend, unit: unit))
        let difference = ((shownTrend - shownStart) * 10).rounded() / 10
        let from = "from \(displayed(shownStart, unit: unit, spoken: spoken, locale: locale))"
        if difference == 0 { return "No change \(from)" }
        let amount = displayed(abs(difference), unit: unit, spoken: spoken, locale: locale)
        return "\(difference < 0 ? "Down" : "Up") \(amount) \(from)"
    }

    /// A weight in the user's unit to one decimal: "79.6 kg", or spoken
    /// "79.6 kilograms".
    public static func weight(_ kilograms: Double, unit: SiriAnswers.WeightUnit, spoken: Bool = false, locale: Locale = .current) -> String {
        displayed(WatchWeightPicker.displayValue(kilograms: kilograms, unit: unit), unit: unit, spoken: spoken, locale: locale)
    }

    private static func displayed(_ value: Double, unit: SiriAnswers.WeightUnit, spoken: Bool, locale: Locale) -> String {
        let number = WatchWeightPicker.rounded(value).formatted(.number.precision(.fractionLength(1)).locale(locale))
        return "\(number) \(spoken ? spokenUnit(unit) : WatchWeightPicker.symbol(unit))"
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
