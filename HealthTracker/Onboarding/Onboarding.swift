import Foundation
import HealthCore
import Observation

/// The device's onboarding state (the welcome, the screen tips and which
/// What's New notes were seen), shared by
/// every window like `ReminderRouter`. It is stored in `UserDefaults` as JSON
/// under `PreferenceKey.onboarding`: device-local, never mirrored to iCloud
/// and never in a backup. Every decision is HealthCore's `OnboardingRules`;
/// this class only stores the result and tells the views.
@Observable
@MainActor
final class Onboarding {
    /// Launch arguments that, with `AppStore.uiTestingArgument` and `YES`,
    /// open the welcome or What's New (with every release's notes) or show
    /// the tips. UI tests otherwise skip them all, so
    /// no test sees a sheet or popover it didn't ask for.
    nonisolated static let showWelcomeArgument = "-show-welcome"
    nonisolated static let showTipsArgument = "-show-tips"
    nonisolated static let showWhatsNewArgument = "-show-whats-new"

    /// The app's one instance, set when it is created. `Commands` can't read
    /// the environment, so Help > Show Welcome and Tips Again reaches the
    /// state through this.
    private(set) static var shared: Onboarding?

    private(set) var settings: OnboardingSettings
    /// What the welcome sheet shows. Once it is a page or nothing, it stays
    /// so: connecting Apple Health or data arriving later must not pull a
    /// page from under the user.
    private(set) var launch = WelcomeLaunch.none
    /// A request to open the welcome that no window has claimed yet.
    private(set) var welcomeRequested: Bool
    /// Whether a window shows the welcome now. Tips wait until it closes:
    /// on iPhone, a popover tip on the screen under the sheet closed it.
    private(set) var isWelcomeVisible = false
    /// The notes an update shows once; empty when there are none or they
    /// were closed. Set at launch only: the running version can't change.
    private(set) var whatsNew: [ReleaseNotes] = []
    /// The line under the iCloud check's title. It keeps its last value once
    /// the check ends, so it doesn't change while the sheet closes.
    private(set) var iCloudNote = ICloudCheckNote.firstMinute
    /// Whether the open whole welcome should offer the user's data from
    /// iCloud, which arrived meanwhile. `useSyncedData` and
    /// `keepSettingUp` answer it.
    private(set) var offersSyncedData = false
    /// Whether a window shows What's New now.
    private(set) var isWhatsNewVisible = false

    @ObservationIgnored private let defaults: UserDefaults
    /// The running version, or `nil` to leave What's New out (unit tests).
    @ObservationIgnored private let version: String?
    /// Reads the app's release notes, only when an update may show them.
    @ObservationIgnored private let releases: () -> [ReleaseNotes]
    /// Watches iCloud during the check, and during the whole welcome that
    /// follows it; `nil` otherwise.
    @ObservationIgnored private var arrival: ICloudArrival?
    @ObservationIgnored private var health: () -> (available: Bool, connected: Bool) = { (false, false) }
    /// The units' iCloud mirror, which waits during that welcome too.
    @ObservationIgnored var preferenceMirror: PreferenceMirror?

    /// Whether screen tips are on.
    var tipsOn: Bool { OnboardingRules.tipsOn(settings) }
    /// Whether a screen may show its tip now: tips are on and neither the
    /// welcome nor What's New is open or about to open.
    var showsTips: Bool { tipsOn && !isWelcomeVisible && !welcomeRequested && whatsNew.isEmpty }
    /// Part of each tip's identity (`OnboardingSettings.tipGeneration`).
    var tipGeneration: Int { settings.tipGeneration }

    init(
        settings: OnboardingSettings, defaults: UserDefaults = .standard,
        version: String? = nil, releases: @escaping () -> [ReleaseNotes] = { [] }
    ) {
        self.settings = settings
        self.defaults = defaults
        self.version = version
        self.releases = releases
        welcomeRequested = false
        Self.shared = self
    }

    /// The instance for this launch. Under UI testing the stored state is
    /// ignored and not overwritten (a test's own actions may save, and the
    /// next launch resets it): the welcome and What's New count as seen and
    /// tips are off, unless `-show-welcome YES`, `-show-whats-new YES` or
    /// `-show-tips YES` asks. Otherwise it is
    /// the stored value, and a missing one (a new install, or an existing
    /// user after updating) is a fresh state.
    static func make(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        defaults: UserDefaults = .standard
    ) -> Onboarding {
        let version = Bundle.main.marketingVersion
        if arguments.contains(AppStore.uiTestingArgument) {
            return Onboarding(
                settings: OnboardingRules.uiTestLaunch(
                    showWelcome: argumentValue(showWelcomeArgument, in: arguments) == "YES",
                    showTips: argumentValue(showTipsArgument, in: arguments) == "YES",
                    showWhatsNew: argumentValue(showWhatsNewArgument, in: arguments) == "YES",
                    version: version),
                defaults: defaults, version: version, releases: ReleaseNotes.bundled)
        }
        return Onboarding(
            settings: load(from: defaults), defaults: defaults, version: version, releases: ReleaseNotes.bundled)
    }

    /// Whether a UI-test launch asks for tips (`-show-tips YES`).
    nonisolated static func showsTipsForTesting(arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(AppStore.uiTestingArgument) && argumentValue(showTipsArgument, in: arguments) == "YES"
    }

    /// Decides what this launch shows, and requests the welcome if that is
    /// anything. Call it once, before any window opens. While the answer is
    /// to check iCloud, every change `arrival` (`nil` without iCloud) reports
    /// decides again; then, while the whole welcome is open, whether to offer
    /// the data that arrived. `health` is whether Apple Health is available and
    /// connected.
    func decideLaunch(
        watching arrival: ICloudArrival?,
        health: @escaping () -> (available: Bool, connected: Bool)
    ) {
        decideWhatsNew()
        self.arrival = arrival
        self.health = health
        arrival?.healthConnected = { health().connected }
        arrival?.onChange = { [weak self] in self?.decide() }
        decide()
    }

    /// Finds the notes this launch shows. With none to show, the version
    /// counts as seen at once; otherwise when the sheet closes. Before the
    /// welcome there are none, and finishing it records the version.
    private func decideWhatsNew() {
        guard let version, settings.welcomeSeen, settings.notesSeenThrough != version else { return }
        whatsNew = OnboardingRules.whatsNew(settings, version: version, releases: releases())
        if whatsNew.isEmpty { recordNotesSeen() }
    }

    private func recordNotesSeen() {
        guard let version else { return }
        let seen = OnboardingRules.notesSeen(settings, version: version)
        if seen != settings { update(seen) }
    }

    /// Claims What's New for the calling window: `true` once, and never
    /// while the welcome is open or about to open. Call it only when the
    /// window can present.
    func claimWhatsNew() -> Bool {
        guard !whatsNew.isEmpty, !isWhatsNewVisible, !welcomeRequested, !isWelcomeVisible else { return false }
        isWhatsNewVisible = true
        return true
    }

    /// The What's New sheet closed, however it closed.
    func finishWhatsNew() {
        isWhatsNewVisible = false
        whatsNew = []
        recordNotesSeen()
    }

    private var facts: WelcomeLaunchFacts {
        let health = health()
        return WelcomeLaunchFacts(
            syncs: arrival != nil,
            account: arrival?.account ?? .unavailable,
            downloadFinished: arrival?.downloadFinished ?? false,
            downloadStalled: arrival?.downloadStalled ?? false,
            hasUserData: arrival?.hasUserData ?? false,
            hadUserDataBefore: arrival?.hadUserDataBefore ?? false,
            setUpNow: arrival?.setUpNow ?? false,
            healthAvailable: health.available,
            healthConnected: health.connected)
    }

    private func decide() {
        // iCloud reports every few seconds, so only real changes are set:
        // setting a value redraws the views that read it.
        guard launch != .full else {
            // It stays until it's answered: iCloud's counts change again as
            // this device uploads what the welcome wrote.
            if !offersSyncedData, OnboardingRules.offersSyncedData(facts) { offersSyncedData = true }
            return
        }
        if let note = arrival?.note, iCloudNote != note { iCloudNote = note }
        let next = OnboardingRules.launch(settings, facts: facts)
        if next == .checkingICloud, !settings.iCloudCheckStarted {
            var started = settings
            started.iCloudCheckStarted = true
            update(started)
        }
        guard next != launch || next == .none else { return }
        launch = next
        welcomeRequested = next != .none && !isWelcomeVisible
        switch next {
        case .checkingICloud:
            break
        case .full where arrival != nil:
            // Data may still arrive, so what the welcome writes stays apart.
            arrival?.setupBegan()
            preferenceMirror?.hold()
        case .full, .appleHealthOnly, .none:
            finishLaunch()
        }
    }

    /// The launch's page is final.
    private func finishLaunch() {
        stopWatching()
        if launch == .none, !settings.welcomeSeen {
            // Another device set the app up: nothing to show, now or later.
            update(OnboardingRules.finished(settings, showTips: tipsOn))
            recordNotesSeen()
        }
    }

    /// Stops following iCloud. What the welcome wrote on this device, if
    /// anything, is the user's from now on and syncs as usual.
    private func stopWatching() {
        offersSyncedData = false
        guard let arrival else { return }
        self.arrival = nil
        arrival.stop()
        arrival.hold?.end()
        preferenceMirror?.release(keepingLocal: true)
    }

    /// The offer's Use iCloud Data: deletes what the welcome wrote on this
    /// device, so the other device's data is all there is, and leaves the
    /// welcome, or only its Apple Health page. It can't be undone, so the
    /// caller also clears the window's undo of what was typed.
    func useSyncedData() {
        guard offersSyncedData, let arrival, let context = arrival.container?.mainContext else { return }
        // If the store can't be read, nothing is deleted and setup goes on.
        guard (try? context.edit(undoManager: nil, { try arrival.hold?.discard(in: context) })) != nil else { return }
        preferenceMirror?.release(keepingLocal: false)
        launch = OnboardingRules.launchWithUserData(facts)
        finishLaunch()
    }

    /// The offer's Continue Setup: what's typed wins, being the newest. It
    /// isn't offered again.
    func keepSettingUp() {
        stopWatching()
    }

    /// The app is in the foreground. iCloud is asked, and the check's clock
    /// runs, only then. The Mac app always counts as in the foreground.
    func sceneDidBecomeActive() {
        arrival?.resume()
    }

    func sceneDidEnterBackground() {
        arrival?.pause()
    }

    /// The iCloud check is on screen.
    func checkDidAppear() {
        arrival?.checkDidAppear()
    }

    /// The iCloud check's Set Up Now.
    func setUpNow() {
        arrival?.stopWaiting()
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

    /// The welcome sheet closed, however it closed. `showTips` is its Show
    /// Tips toggle, which only the whole welcome has.
    func finishWelcome(showTips: Bool) {
        isWelcomeVisible = false
        switch launch {
        case .checkingICloud:
            // Not finished: the system closed it, so a window opens it again.
            welcomeRequested = true
            return
        case .none:
            // Data arrived, which `decide` recorded.
            return
        case .appleHealthOnly:
            update(OnboardingRules.finished(settings, showTips: tipsOn))
        case .full:
            update(OnboardingRules.finished(settings, showTips: showTips))
        }
        // Whoever just set up the app has no use for what changed in it.
        recordNotesSeen()
        stopWatching()
        launch = .none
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

    /// Show Welcome and Tips Again: tips on and new, and the whole welcome
    /// requested. It never checks iCloud, and ends a check that is showing.
    func showWelcomeAndTipsAgain() {
        update(OnboardingRules.shownAgain(settings))
        launch = .full
        stopWatching()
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
