import Foundation

/// What the Calories widget shows at one moment. The views only lay it out.
///
/// A snapshot's figures are shown only on its own day. After that nobody has
/// looked: food may already be logged on another device, and the day's Active
/// Energy isn't known. So the widget says it is waiting, as the watch's Today
/// page does, instead of showing yesterday's figures or a full goal.
public struct WidgetCalories: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case current
        /// The snapshot is another day's.
        case waiting
        /// There is no snapshot, or it can't be read.
        case noData
        /// Drawn before there is an entry, and while the device is locked.
        case placeholder
    }

    /// A macro's line in the medium size.
    public struct MacroLine: Equatable, Sendable, Identifiable {
        public let macro: Macro
        public let name: String
        /// "62 g", "≥ 62 g" when some foods don't list it, or "Not listed".
        public let value: String
        public let accessibilityText: String

        public var id: Macro { macro }
    }

    public let state: State
    /// The figures and the ring, or dashes when there are none to show.
    public let figures: WatchComplication
    /// Empty when there are no figures to show.
    public let macros: [MacroLine]
    /// "As of 10:12", when the app last wrote the figures.
    public let asOf: String?

    /// The state of `snapshot` at `now`.
    public init(snapshot: WidgetSnapshot?, now: Date, timeZone: TimeZone, locale: Locale = .current) {
        guard let snapshot else {
            self.init(empty: .noData)
            return
        }
        // Not only an earlier day: after flying west, "tomorrow" isn't today.
        guard snapshot.day == LoggedDay(date: now, timeZone: timeZone) else {
            self.init(empty: .waiting)
            return
        }
        var time = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        time.timeZone = timeZone
        self.init(
            state: .current,
            figures: WatchComplication(snapshot, locale: locale),
            macros: Self.macroLines(snapshot, locale: locale),
            asOf: "As of \(snapshot.createdAt.formatted(time))"
        )
    }

    private init(empty state: State) {
        self.init(state: state, figures: WatchComplication(snapshot: nil), macros: [], asOf: nil)
    }

    private init(state: State, figures: WatchComplication, macros: [MacroLine], asOf: String?) {
        self.state = state
        self.figures = figures
        self.macros = macros
        self.asOf = asOf
    }

    /// Dashes, never sample figures: the system may show it on a locked
    /// device, where a sample would pass for the real thing.
    public static let placeholder = WidgetCalories(empty: .placeholder)

    /// The inline Lock Screen size's one line.
    public var inline: String {
        switch state {
        case .current: figures.inline
        case .waiting, .noData: "Open HealthTracker"
        case .placeholder: "Calories"
        }
    }

    /// The first line when there are no figures.
    public var title: String {
        state == .waiting ? "Waiting for Today’s Calories" : "Calories"
    }

    /// What to do when there are no figures; `nil` when there are.
    public var message: String? {
        switch state {
        case .waiting: "Open HealthTracker to update"
        case .noData: "Open HealthTracker to see today’s calories"
        case .current, .placeholder: nil
        }
    }

    /// What VoiceOver reads. `includingDetails` adds the macros and the time.
    public func accessibilityLabel(includingDetails: Bool) -> String {
        guard state == .current else {
            return [title, message].compactMap(\.self).joined(separator: ". ")
        }
        guard includingDetails else { return figures.accessibilityLabel }
        return ([figures.accessibilityLabel] + macros.map(\.accessibilityText) + [asOf].compactMap(\.self))
            .joined(separator: ", ")
    }

    /// What VoiceOver reads while the system hides the figures.
    public static let hiddenAccessibilityLabel = "Calories, hidden while locked"

    static func macroLines(_ snapshot: WidgetSnapshot, locale: Locale = .current) -> [MacroLine] {
        Macro.allCases.map { macro in
            let name = macro.nutrient.name
            let total = snapshot.total(of: macro)
            guard let grams = total.grams else {
                return MacroLine(macro: macro, name: name, value: "Not listed", accessibilityText: "\(name) not listed")
            }
            // As the app's nutrient rows format it.
            let amount = "\(grams.formatted(.number.precision(.fractionLength(0...1)).locale(locale))) g"
            return MacroLine(
                macro: macro,
                name: name,
                value: total.isLowerBound ? "≥ \(amount)" : amount,
                accessibilityText: total.isLowerBound ? "\(name) at least \(amount)" : "\(name) \(amount)"
            )
        }
    }
}

/// What the widget shows from now on, without the app running.
public struct WidgetTimeline: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public let date: Date
        public let calories: WidgetCalories
    }

    public let entries: [Entry]
    /// When WidgetKit should ask again. The app's own reloads come sooner.
    public let refresh: Date

    /// Today's figures end at midnight in `timeZone`. The widget is asked
    /// again then, so it finds what the app may have written since. With no
    /// snapshot it is asked after an hour: after a restart, the file can't be
    /// read until the device is first unlocked.
    public init(snapshot: WidgetSnapshot?, now: Date, timeZone: TimeZone, locale: Locale = .current) {
        let midnight = LoggedDay(date: now, timeZone: timeZone).adding(days: 1).start(in: timeZone)
        func entry(at date: Date) -> Entry {
            Entry(date: date, calories: WidgetCalories(snapshot: snapshot, now: date, timeZone: timeZone, locale: locale))
        }
        let first = entry(at: now)
        entries = first.calories.state == .current ? [first, entry(at: midnight)] : [first]
        refresh = snapshot == nil ? now.addingTimeInterval(3600) : midnight
    }
}

/// The link a widget opens the app with. No URL scheme is registered for it:
/// the system hands a widget's link to its own app, and a registered scheme
/// would let any web page or app open HealthTracker.
public enum WidgetLink {
    public static let today = URL(string: "healthtracker://today")!

    public static func opensToday(_ url: URL) -> Bool {
        url.scheme == today.scheme && url.host() == today.host()
    }
}
