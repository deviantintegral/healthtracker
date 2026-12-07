import Foundation

/// The watch's weight picker: a value in the iPhone's weight unit, set with
/// the Digital Crown in steps of 0.1. Storage is always kilograms.
public enum WatchWeightPicker {
    public static let step = 0.1

    /// The values the crown can reach. They only stop a runaway spin; the
    /// iPhone's weight form only checks the value is above zero.
    public static func bounds(_ unit: SiriAnswers.WeightUnit) -> ClosedRange<Double> {
        switch unit {
        case .kilograms: 20...300
        case .pounds: 45...660
        }
    }

    /// Where the crown starts: the latest weight in `unit`, rounded to the
    /// step, else 70 kg or 155 lb.
    public static func startingValue(latestKilograms: Double?, unit: SiriAnswers.WeightUnit) -> Double {
        guard let latestKilograms else {
            return unit == .kilograms ? 70 : 155
        }
        return clamp(rounded(displayValue(kilograms: latestKilograms, unit: unit)), to: unit)
    }

    /// A value rounded to the nearest step.
    public static func rounded(_ value: Double) -> Double {
        (value / step).rounded() * step
    }

    public static func clamp(_ value: Double, to unit: SiriAnswers.WeightUnit) -> Double {
        let range = bounds(unit)
        return min(max(value, range.lowerBound), range.upperBound)
    }

    public static func displayValue(kilograms: Double, unit: SiriAnswers.WeightUnit) -> Double {
        Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unitMass(unit)).value
    }

    /// The picked value in kilograms, the same `Measurement` conversion the
    /// iPhone's weight form uses.
    public static func kilograms(fromDisplayValue value: Double, unit: SiriAnswers.WeightUnit) -> Double {
        Measurement(value: value, unit: unitMass(unit)).converted(to: .kilograms).value
    }

    /// Whether a request's weight is one the picker could have made, in
    /// either unit.
    public static func acceptsKilograms(_ kilograms: Double) -> Bool {
        // Half a step of slack for rounding at the ends.
        let range = bounds(.kilograms)
        return kilograms.isFinite && kilograms >= range.lowerBound - step / 2 && kilograms <= range.upperBound + step / 2
    }

    /// The value with its unit, for example "82.4 kg".
    public static func text(_ value: Double, unit: SiriAnswers.WeightUnit, locale: Locale = .current) -> String {
        let number = rounded(value).formatted(.number.precision(.fractionLength(1)).locale(locale))
        return "\(number) \(symbol(unit))"
    }

    /// The Weight screen's line about the latest weight, for example
    /// "Last: 72.4 kg · Today 7:42", or "Last: 72.4 kg · Mar 8" for an
    /// earlier day.
    public static func lastText(
        _ weight: WatchSnapshot.LatestWeight,
        unit: SiriAnswers.WeightUnit,
        now: Date = .now,
        timeZone: TimeZone = .current,
        locale: Locale = .current
    ) -> String {
        let value = text(displayValue(kilograms: weight.kilograms, unit: unit), unit: unit, locale: locale)
        var style = Date.FormatStyle(locale: locale, timeZone: timeZone)
        let when: String
        if LoggedDay(date: weight.timestamp, timeZone: timeZone) == LoggedDay(date: now, timeZone: timeZone) {
            style = style.hour().minute()
            when = "Today \(weight.timestamp.formatted(style))"
        } else {
            style = style.month(.abbreviated).day()
            when = weight.timestamp.formatted(style)
        }
        return "Last: \(value) · \(when)"
    }

    public static func symbol(_ unit: SiriAnswers.WeightUnit) -> String {
        switch unit {
        case .kilograms: "kg"
        case .pounds: "lb"
        }
    }

    private static func unitMass(_ unit: SiriAnswers.WeightUnit) -> UnitMass {
        switch unit {
        case .kilograms: .kilograms
        case .pounds: .pounds
        }
    }
}

/// The Today glance's wording on the watch.
public enum WatchGlanceText {
    /// An energy in the snapshot's unit, for example "1,850 kcal".
    public static func energy(_ kilocalories: Double, unit: EnergyUnit, locale: Locale = .current) -> String {
        SiriAnswers.energy(kilocalories, units: SiriAnswers.Units(energy: unit, weight: .kilograms, locale: locale))
    }

    /// "Left" or "Over" and the amount, or `nil` with no goal. An amount
    /// that rounds to zero is "left", as on the iPhone.
    public static func remaining(_ remaining: RemainingCalories, unit: EnergyUnit, locale: Locale = .current) -> (label: String, value: String)? {
        guard case .kilocalories(let left) = remaining else { return nil }
        let isOver = unit.value(fromKilocalories: left).rounded() < 0
        return (isOver ? "Over" : "Left", energy(abs(left), unit: unit, locale: locale))
    }
}
