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
    /// The figure alone, for a circular centre or a corner, for example "820".
    public var shortValue: String
    /// The word with the figure in the circular and corner families: "left", "over" or
    /// "eaten"; empty with no snapshot.
    public var caption: String
    /// One line for the inline family, for example "820 kcal left".
    public var inline: String
    /// The rectangular family's first line, for example "Left 820 kcal".
    public var title: String
    /// The rectangular family's second line, for example
    /// "1,180 eaten of 2,000 kcal" (eaten of the goal, naming the unit for
    /// the bare figures), or what to do with no snapshot; `nil` without a
    /// goal.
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
            self.init(noData: ())
            return
        }
        self.init(
            eatenKilocalories: snapshot.eatenKilocalories,
            goalKilocalories: snapshot.goalKilocalories,
            remaining: snapshot.remaining,
            energyUnit: snapshot.energyUnit,
            locale: locale
        )
    }

    private init(noData: Void) {
        let dash = Self.placeholder
        label = "Calories"
        value = dash
        shortValue = dash
        caption = ""
        inline = dash
        title = "Calories"
        // The short form of the Today page's "Waiting for Your iPhone" state.
        detail = "Open HealthTracker on your iPhone"
        gaugeFraction = nil
        isOver = false
        hasData = false
        accessibilityLabel = "No calorie data yet"
    }

    /// The same from plain figures. The iPhone, iPad and Mac widget uses it
    /// too, so every surface words the day alike.
    public init(
        eatenKilocalories: Double,
        goalKilocalories: Double?,
        remaining: RemainingCalories,
        energyUnit unit: EnergyUnit,
        locale: Locale = .current
    ) {
        hasData = true
        let remainingKilocalories: Double? = if case .kilocalories(let value) = remaining { value } else { nil }
        func energy(_ kilocalories: Double) -> String {
            WatchGlanceText.energy(kilocalories, unit: unit, locale: locale)
        }
        func number(_ kilocalories: Double) -> String {
            // Rounds as `WatchGlanceText.energy` does; "-0" is never shown.
            let converted = unit.value(fromKilocalories: kilocalories)
            return (converted == 0 ? 0 : converted).formatted(.number.precision(.fractionLength(0...0)).locale(locale))
        }

        if let goal = goalKilocalories, let left = WatchGlanceText.remaining(remaining, unit: unit, locale: locale) {
            let amount = abs(remainingKilocalories ?? 0)
            label = left.label
            value = left.value
            shortValue = number(amount)
            isOver = left.label == "Over"
            caption = left.label.lowercased()
            inline = "\(left.value) \(caption)"
            title = "\(left.label) \(left.value)"
            let eatenOfGoal = "\(number(eatenKilocalories)) eaten of \(energy(goal))"
            detail = eatenOfGoal
            // Against the day's allowance (eaten plus what's left, so Active
            // Energy counts), so the ring is full only when the label says
            // "Over".
            let allowance = eatenKilocalories + (remainingKilocalories ?? 0)
            gaugeFraction = isOver ? 1 : (allowance > 0 ? min(max(eatenKilocalories / allowance, 0), 1) : 0)
            accessibilityLabel = "\(inline), \(eatenOfGoal)"
        } else {
            let eaten = energy(eatenKilocalories)
            label = "Eaten"
            value = eaten
            shortValue = number(eatenKilocalories)
            caption = "eaten"
            isOver = false
            inline = "\(eaten) eaten"
            title = "Eaten \(eaten)"
            detail = nil
            gaugeFraction = nil
            accessibilityLabel = inline
        }
    }

    /// The figures a complication push depends on, as whole numbers in the
    /// snapshot's unit, as the complications show them: a change that moves
    /// no shown digit (Active Energy adding a fraction) doesn't spend
    /// watchOS's daily push budget. Anything else in a snapshot (meals,
    /// foods, weight, times) doesn't change what the complications draw.
    public struct Figures: Equatable, Sendable {
        public var eaten: Double
        public var goal: Double?
        public var remaining: Double?
        public var day: LoggedDay
        public var energyUnit: EnergyUnit

        public init(_ snapshot: WatchSnapshot) {
            let unit = snapshot.energyUnit
            func shown(_ kilocalories: Double) -> Double {
                unit.value(fromKilocalories: kilocalories).rounded()
            }
            eaten = shown(snapshot.eatenKilocalories)
            goal = snapshot.goalKilocalories.map(shown)
            remaining = snapshot.remainingKilocalories.map(shown)
            day = snapshot.day
            energyUnit = unit
        }
    }

    /// Whether the iPhone should push a complication update: the figures
    /// differ from the last push, or nothing has been pushed yet.
    public static func needsPush(_ new: WatchSnapshot, lastPushed: Figures?) -> Bool {
        Figures(new) != lastPushed
    }
}
