import Foundation

/// The app's top-level sections. Drives the iOS tabs, the macOS sidebar and
/// the View menu commands.
enum AppSection: String, CaseIterable, Identifiable {
    case today
    case log
    case foods
    case weight
    case trends

    var id: Self { self }

    var title: String {
        switch self {
        case .today: String(localized: "Today")
        case .log: String(localized: "Log")
        case .foods: String(localized: "Foods")
        case .weight: String(localized: "Weight")
        case .trends: String(localized: "Trends")
        }
    }

    var systemImage: String {
        switch self {
        case .today: "sun.max"
        case .log: "list.bullet.rectangle"
        case .foods: "fork.knife"
        case .weight: "figure.arms.open"
        case .trends: "chart.xyaxis.line"
        }
    }

    /// Stable identifier for the macOS sidebar row, used by UI tests.
    var accessibilityIdentifier: String { "section-\(rawValue)" }
}
