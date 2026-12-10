import SwiftUI

/// The Settings panes, in order: rows of the iOS Settings list and tabs of
/// the Mac Settings window.
enum SettingsPane: String, Hashable, CaseIterable, Identifiable {
    case myGoals
    /// iPhone and iPad only: the Mac has no reminders.
    case reminders
    case units
    case health
    case backup
    case about

    var id: String { rawValue }

    /// The panes this platform shows, in order.
    static var available: [SettingsPane] {
        #if os(iOS)
        allCases
        #else
        allCases.filter { $0 != .reminders }
        #endif
    }

    var title: LocalizedStringKey {
        switch self {
        case .myGoals: "My Goals"
        case .reminders: "Reminders"
        case .units: "Units"
        case .health: "Apple Health"
        case .backup: "Backup & Restore"
        case .about: "About"
        }
    }

    var systemImage: String {
        switch self {
        case .myGoals: "target"
        case .reminders: "bell"
        case .units: "ruler"
        case .health: "heart"
        case .backup: "externaldrive"
        case .about: "info.circle"
        }
    }

    var accessibilityIdentifier: String { "settings-pane-\(rawValue)" }
}

#if os(macOS)
/// The Mac Settings window's selected tab. Shared through the environment so
/// other windows can open Settings on a pane. In memory only.
@Observable
final class SettingsSelection {
    var pane: SettingsPane = .myGoals
}
#endif
