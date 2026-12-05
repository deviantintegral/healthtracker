/// Decides how one preference moves between this device's local store and
/// iCloud key-value storage. Pure, so the app's mirror stays thin.
///
/// Values are raw strings (for example `"kg"` or `"kJ"`). Only values in
/// `validValues` ever move, so an unknown unit from a newer app version isn't
/// applied, and a locale default (no stored value) is never uploaded.
public enum PreferenceSyncRule {
    public enum Event: Sendable, CaseIterable {
        /// The app started the mirror.
        case startup
        /// The value in this device's store changed.
        case localChange
        /// iCloud delivered a change from another device.
        case cloudChange
    }

    public enum Action: Equatable, Sendable {
        case none
        /// Write the value to this device's store.
        case setLocal(String)
        /// Write the value to iCloud.
        case setCloud(String)
    }

    /// What to write for one key. Equal values write nothing, so a value the
    /// mirror writes itself never echoes back.
    public static func action(for event: Event, local: String?, cloud: String?, validValues: Set<String>) -> Action {
        let local = local.flatMap { validValues.contains($0) ? $0 : nil }
        let cloud = cloud.flatMap { validValues.contains($0) ? $0 : nil }
        guard local != cloud else { return .none }
        switch event {
        case .startup:
            // A value already in iCloud wins; otherwise share this device's
            // explicit choice.
            if let cloud { return .setLocal(cloud) }
            if let local { return .setCloud(local) }
            return .none
        case .localChange:
            // Only `PreferenceKey.resetForUITesting` removes a value, and
            // that mustn't clear every device.
            return local.map(Action.setCloud) ?? .none
        case .cloudChange:
            // A removal in iCloud (such as an account change) keeps the
            // device's value.
            return cloud.map(Action.setLocal) ?? .none
        }
    }
}
