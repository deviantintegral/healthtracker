import Foundation

/// What the Apple Watch complications draw, from the latest `WatchSnapshot`,
/// and the rule for when the iPhone pushes a new one. The widget views only
/// lay this out.
///
/// With a goal the figure is what is left ("Left", or "Over" past the goal);
/// without one it is what has been eaten. With no snapshot the figures are
/// "—", and the rectangular family says to open the iPhone app. An old day's
/// snapshot is shown as it is: the watch shows the last figures it was sent.
public struct WatchComplication: Equatable, Sendable {
    /// What the value is: "Left", "Over", "Eaten", or "Calories" with no
    /// snapshot.
    public var label: String
    /// The main figure with its unit, for example "820 kcal".
    public var value: String
    /// The figure alone, for a circular centre, for example "820".
    public var shortValue: String
    /// The word under the circular centre's figure: "left", "over" or
    /// "eaten"; empty with no snapshot.
    public var caption: String
    /// The corner family's text, for example "820 left" or "120 over".
    public var compact: String
    /// One line for the inline family, for example "820 kcal left".
    public var inline: String
    /// The rectangular family's first line, for example "Left 820 kcal".
    public var title: String
    /// The rectangular family's second line, for example
    /// "1,180 eaten · 2,000 goal", or what to do with no snapshot; `nil`
    /// without a goal.
    public var detail: String?
    /// Eaten against the day's allowance (eaten plus what's left), clamped
    /// to 0...1 and full when over; `nil` without a goal or snapshot.
    public var gaugeFraction: Double?
    public var isOver: Bool
    /// Whether there was a snapshot to show.
    public var hasData: Bool
    public var accessibilityLabel: String

    public static let placeholder = "—"

    public init(snapshot: WatchSnapshot?, locale: Locale = .current) {
        guard let snapshot else {
            let dash = Self.placeholder
            label = "Calories"
            value = dash
            shortValue = dash
            caption = ""
            compact = dash
            inline = dash
            title = "Calories"
            // As the watch app's Today page says.
            detail = "Open HealthTracker on your iPhone"
            gaugeFraction = nil
            isOver = false
            hasData = false
            accessibilityLabel = "No calorie data yet"
            return
        }
        hasData = true
        let unit = snapshot.energyUnit
        func energy(_ kilocalories: Double) -> String {
            WatchGlanceText.energy(kilocalories, unit: unit, locale: locale)
        }
        func number(_ kilocalories: Double) -> String {
            // Rounds as `WatchGlanceText.energy` does; "-0" is never shown.
            let converted = unit.value(fromKilocalories: kilocalories)
            return (converted == 0 ? 0 : converted).formatted(.number.precision(.fractionLength(0...0)).locale(locale))
        }

        if let goal = snapshot.goalKilocalories, let left = WatchGlanceText.remaining(snapshot.remaining, unit: unit, locale: locale) {
            let amount = abs(snapshot.remainingKilocalories ?? 0)
            label = left.label
            value = left.value
            shortValue = number(amount)
            isOver = left.label == "Over"
            caption = left.label.lowercased()
            compact = "\(shortValue) \(caption)"
            inline = "\(left.value) \(caption)"
            title = "\(left.label) \(left.value)"
            detail = "\(number(snapshot.eatenKilocalories)) eaten · \(number(goal)) goal"
            // Against the day's allowance (eaten plus what's left, so Active
            // Energy counts), so the ring is full only when the label says
            // "Over".
            let allowance = snapshot.eatenKilocalories + (snapshot.remainingKilocalories ?? 0)
            gaugeFraction = isOver ? 1 : (allowance > 0 ? min(max(snapshot.eatenKilocalories / allowance, 0), 1) : 0)
            accessibilityLabel = "\(inline), \(number(snapshot.eatenKilocalories)) eaten of \(number(goal))"
        } else {
            let eaten = energy(snapshot.eatenKilocalories)
            label = "Eaten"
            value = eaten
            shortValue = number(snapshot.eatenKilocalories)
            caption = "eaten"
            compact = "\(shortValue) eaten"
            isOver = false
            inline = "\(eaten) eaten"
            title = "Eaten \(eaten)"
            detail = nil
            gaugeFraction = nil
            accessibilityLabel = inline
        }
    }

    /// The figures a complication push depends on. Anything else in a
    /// snapshot (meals, foods, weight, times) doesn't change what the
    /// complications draw.
    public struct Figures: Equatable, Sendable {
        public var eatenKilocalories: Double
        public var goalKilocalories: Double?
        public var remainingKilocalories: Double?
        public var day: LoggedDay
        public var energyUnit: EnergyUnit

        public init(_ snapshot: WatchSnapshot) {
            eatenKilocalories = snapshot.eatenKilocalories
            goalKilocalories = snapshot.goalKilocalories
            remainingKilocalories = snapshot.remainingKilocalories
            day = snapshot.day
            energyUnit = snapshot.energyUnit
        }
    }

    /// Whether the iPhone should push a complication update: the figures
    /// differ from the last push, or nothing has been pushed yet.
    public static func needsPush(_ new: WatchSnapshot, lastPushed: Figures?) -> Bool {
        Figures(new) != lastPushed
    }
}
