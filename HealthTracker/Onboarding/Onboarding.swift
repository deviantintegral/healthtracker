import Foundation
import HealthCore
import Observation

/// The device's onboarding state (the welcome and the screen tips), shared by
/// every window like `ReminderRouter`. It is stored in `UserDefaults` as JSON
/// under `PreferenceKey.onboarding`: device-local, never mirrored to iCloud
/// and never in a backup. Every decision is HealthCore's `OnboardingRules`;
/// this class only stores the result and tells the views.
@Observable
@MainActor
final class Onboarding {
    /// Launch arguments that, with `AppStore.uiTestingArgument` and `YES`,
    /// open the welcome or show the tips. UI tests otherwise skip both, so
    /// no test sees a sheet or popover it didn't ask for.
    nonisolated static let showWelcomeArgument = "-show-welcome"
    nonisolated static let showTipsArgument = "-show-tips"

    /// The app's one instance, set when it is created. `Commands` can't read
    /// the environment, so Help > Show Welcome and Tips Again reaches the
    /// state through this.
    private(set) static var shared: Onboarding?

    private(set) var settings: OnboardingSettings
    /// A request to open the welcome that no window has claimed yet.
    private(set) var welcomeRequested: Bool
    /// Whether a window shows the welcome now. Tips wait until it closes:
    /// on iPhone, a popover tip on the screen under the sheet closed it.
    private(set) var isWelcomeVisible = false

    @ObservationIgnored private let defaults: UserDefaults

    /// Whether screen tips are on.
    var tipsOn: Bool { OnboardingRules.tipsOn(settings) }
    /// Whether a screen may show its tip now: tips are on and the welcome
    /// isn't open or about to open.
    var showsTips: Bool { tipsOn && !isWelcomeVisible && !welcomeRequested }
    /// Part of each tip's identity (`OnboardingSettings.tipGeneration`).
    var tipGeneration: Int { settings.tipGeneration }

    init(settings: OnboardingSettings, defaults: UserDefaults = .standard) {
        self.settings = settings
        self.defaults = defaults
        welcomeRequested = OnboardingRules.showsWelcome(settings)
        Self.shared = self
    }

    /// The instance for this launch. Under UI testing the stored state is
    /// ignored and not overwritten (a test's own actions may save, and the
    /// next launch resets it): the welcome counts as seen and tips are off,
    /// unless `-show-welcome YES` or `-show-tips YES` asks. Otherwise it is
    /// the stored value, and a missing one (a new install, or an existing
    /// user after updating) is a fresh state.
    static func make(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        defaults: UserDefaults = .standard
    ) -> Onboarding {
        if arguments.contains(AppStore.uiTestingArgument) {
            return Onboarding(
                settings: OnboardingRules.uiTestLaunch(
                    showWelcome: argumentValue(showWelcomeArgument, in: arguments) == "YES",
                    showTips: argumentValue(showTipsArgument, in: arguments) == "YES"),
                defaults: defaults)
        }
        return Onboarding(settings: load(from: defaults), defaults: defaults)
    }

    /// Whether a UI-test launch asks for tips (`-show-tips YES`).
    nonisolated static func showsTipsForTesting(arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(AppStore.uiTestingArgument) && argumentValue(showTipsArgument, in: arguments) == "YES"
    }

    /// Claims the welcome request for the calling window: `true` once per
    /// request, so only one window presents it. Call it only when the window
    /// can present.
    func claimWelcome() -> Bool {
        guard welcomeRequested else { return false }
        welcomeRequested = false
        isWelcomeVisible = true
        return true
    }

    /// The welcome closed, however it closed. `showTips` is its Show Tips
    /// toggle.
    func finishWelcome(showTips: Bool) {
        isWelcomeVisible = false
        update(OnboardingRules.finished(settings, showTips: showTips))
    }

    /// Settings > About's Show Tips, switched off: no screen shows a tip.
    func turnOffTips() {
        update(OnboardingRules.tipsTurnedOff(settings))
    }

    /// Show Tips switched on. Tips already closed stay closed; Show Welcome
    /// and Tips Again is what shows them again.
    func turnOnTips() {
        update(OnboardingRules.tipsTurnedOn(settings))
    }

    /// Show Welcome and Tips Again: tips on and new, and the welcome requested.
    func showWelcomeAndTipsAgain() {
        update(OnboardingRules.shownAgain(settings))
        // Already open (Help while the welcome shows): no second request,
        // which would reopen it after it closes.
        welcomeRequested = !isWelcomeVisible
    }

    private func update(_ new: OnboardingSettings) {
        settings = new
        guard let data = try? JSONEncoder().encode(new) else { return }
        defaults.set(data, forKey: PreferenceKey.onboarding)
    }

    private static func load(from defaults: UserDefaults) -> OnboardingSettings {
        guard
            let data = defaults.data(forKey: PreferenceKey.onboarding),
            let settings = try? JSONDecoder().decode(OnboardingSettings.self, from: data)
        else { return OnboardingSettings() }
        return settings
    }

    /// The value after `name` in the launch arguments.
    nonisolated private static func argumentValue(_ name: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }
}
