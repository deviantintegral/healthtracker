import Foundation

// The welcome, screen tips and What's New: what to show, in what order, and what each
// choice changes. The app stores the settings in UserDefaults (device-local,
// never synced or backed up) and draws the result; every decision is here.

/// What a device remembers about onboarding. Each key has a default, so a
/// value stored by an older version, or none at all (an existing user after
/// updating), reads as a fresh state: welcome not seen, tips on, generation 0.
public struct OnboardingSettings: Codable, Equatable, Sendable {
    /// Whether the welcome has been shown (and closed) on this device.
    public var welcomeSeen: Bool
    /// Whether the user turned every screen tip off.
    public var tipsOff: Bool
    /// Part of each tip's identity. Showing tips again bumps it, so the tip
    /// framework sees new tips it hasn't shown.
    public var tipGeneration: Int
    /// The newest version whose What's New notes this device has seen, or
    /// needn't see because it was set up with that version. `nil` before the
    /// first version that had notes.
    public var notesSeenThrough: String?
    /// Whether a first launch began waiting for iCloud and hasn't finished.
    /// Data here at the next launch may then be only part of what's coming.
    public var iCloudCheckStarted: Bool

    public init(
        welcomeSeen: Bool = false, tipsOff: Bool = false, tipGeneration: Int = 0, notesSeenThrough: String? = nil,
        iCloudCheckStarted: Bool = false
    ) {
        self.welcomeSeen = welcomeSeen
        self.tipsOff = tipsOff
        self.tipGeneration = tipGeneration
        self.notesSeenThrough = notesSeenThrough
        self.iCloudCheckStarted = iCloudCheckStarted
    }

    private enum CodingKeys: String, CodingKey {
        case welcomeSeen, tipsOff, tipGeneration, notesSeenThrough, iCloudCheckStarted
    }

    /// Missing keys take their defaults, so a later field never makes the
    /// stored value unreadable.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        welcomeSeen = try container.decodeIfPresent(Bool.self, forKey: .welcomeSeen) ?? false
        tipsOff = try container.decodeIfPresent(Bool.self, forKey: .tipsOff) ?? false
        tipGeneration = try container.decodeIfPresent(Int.self, forKey: .tipGeneration) ?? 0
        notesSeenThrough = try container.decodeIfPresent(String.self, forKey: .notesSeenThrough)
        iCloudCheckStarted = try container.decodeIfPresent(Bool.self, forKey: .iCloudCheckStarted) ?? false
    }
}

/// A page of the welcome, in the order it is shown.
public enum WelcomeStep: String, CaseIterable, Sendable {
    case intro
    case appleHealth
    case units
    case profile
    case weightGoal
}

/// The welcome's last button: Skip until anything was entered on its goal
/// pages, then Done. The app owns the words.
public enum WelcomeFinish: Equatable, Sendable {
    case skip
    case done
}

/// What skipping the welcome would throw away, when it has to ask first. The
/// app owns the words.
public enum WelcomeSkipConfirmation: Equatable, Sendable {
    /// A typed Current Weight or Height on Profile.
    case profile
    /// A typed Goal Weight or Daily Goal on Weight Goal.
    case goals
}

/// What to do with the welcome's Current Weight field when it is saved.
public enum WelcomeWeightAction: Equatable, Sendable {
    /// Nothing to save: empty, not above zero, or the prefilled weight unchanged.
    case none
    /// Log a new weigh-in.
    case log
    /// Correct the weigh-in this visit already logged, so retyping never adds a second.
    case correct
}

/// What a launch shows before the app itself.
public enum WelcomeLaunch: Equatable, Sendable {
    /// No welcome.
    case none
    /// Wait for another device's data before deciding.
    case checkingICloud
    /// Another device set the app up; only Apple Health, which is per device.
    case appleHealthOnly
    /// The whole welcome.
    case full
}

/// Whether iCloud can bring data to this device.
public enum ICloudAccount: Equatable, Sendable {
    /// Not answered yet.
    case unknown
    case available
    case unavailable
}

/// What the app knows at launch, which it gathers again whenever it changes.
public struct WelcomeLaunchFacts: Equatable, Sendable {
    /// Whether this build mirrors its data to iCloud.
    public var syncs: Bool
    public var account: ICloudAccount
    /// Whether everything in iCloud is here, or it has nothing
    /// (`ICloudDownload.isFinished`).
    public var downloadFinished: Bool
    /// Whether nothing more seems to be coming, although something is missing
    /// (`ICloudDownload.hasStalled`). Enough only with the user's data here.
    public var downloadStalled: Bool
    /// Whether the store holds the user's data, other than what the welcome
    /// wrote on this device.
    public var hasUserData: Bool
    /// Whether that data was here before any check of iCloud.
    public var hadUserDataBefore: Bool
    /// Whether the user chose Set Up Now, or left a welcome half done.
    public var setUpNow: Bool
    public var healthAvailable: Bool
    public var healthConnected: Bool

    public init(
        syncs: Bool, account: ICloudAccount, downloadFinished: Bool, downloadStalled: Bool, hasUserData: Bool,
        hadUserDataBefore: Bool, setUpNow: Bool, healthAvailable: Bool, healthConnected: Bool
    ) {
        self.syncs = syncs
        self.account = account
        self.downloadFinished = downloadFinished
        self.downloadStalled = downloadStalled
        self.hasUserData = hasUserData
        self.hadUserDataBefore = hadUserDataBefore
        self.setUpNow = setUpNow
        self.healthAvailable = healthAvailable
        self.healthConnected = healthConnected
    }

    /// Whether the user's data is here and no more of it is on its way.
    var userDataIsHere: Bool {
        hasUserData && (downloadFinished || downloadStalled)
    }
}

/// The onboarding decisions.
public enum OnboardingRules {
    /// What a launch shows. Show Welcome and Tips Again (a tip generation above
    /// zero) asks for the whole welcome, so it never checks iCloud. Otherwise
    /// it waits until iCloud has finished downloading. The whole welcome opens
    /// by itself only when iCloud is unavailable or has none of the user's
    /// data; without an answer it waits, until Set Up Now.
    public static func launch(_ settings: OnboardingSettings, facts: WelcomeLaunchFacts) -> WelcomeLaunch {
        if settings.welcomeSeen { return .none }
        if settings.tipGeneration > 0 || !facts.syncs { return .full }
        if facts.setUpNow { return .full }
        if facts.hadUserDataBefore { return launchWithUserData(facts) }
        if facts.userDataIsHere { return launchWithUserData(facts) }
        guard facts.downloadFinished || facts.account == .unavailable else { return .checkingICloud }
        return facts.hasUserData ? launchWithUserData(facts) : .full
    }

    /// What is left to show once the user's data is here: Apple Health, which
    /// each device connects for itself.
    public static func launchWithUserData(_ facts: WelcomeLaunchFacts) -> WelcomeLaunch {
        facts.healthAvailable && !facts.healthConnected ? .appleHealthOnly : .none
    }

    /// Whether the open whole welcome offers the user's synced data instead of
    /// what they are entering: once all of it is here.
    public static func offersSyncedData(_ facts: WelcomeLaunchFacts) -> Bool {
        facts.syncs && facts.userDataIsHere
    }

    /// Whether screen tips are on.
    public static func tipsOn(_ settings: OnboardingSettings) -> Bool {
        !settings.tipsOff
    }

    /// The welcome's pages for a device. Apple Health is offered only where it
    /// exists and isn't connected yet.
    public static func steps(healthAvailable: Bool, healthConnected: Bool) -> [WelcomeStep] {
        var steps: [WelcomeStep] = [.intro]
        if healthAvailable && !healthConnected {
            steps.append(.appleHealth)
        }
        steps.append(contentsOf: [.units, .profile, .weightGoal])
        return steps
    }

    /// A setup page's place in the welcome, for "Step 2 of 3": its number
    /// (from 1) and the number of setup pages. The intro isn't a setup page, so
    /// it (and a step not in the list) has none.
    public static func progress(of step: WelcomeStep, in steps: [WelcomeStep]) -> (number: Int, total: Int)? {
        let setup = steps.filter { $0 != .intro }
        guard let index = setup.firstIndex(of: step) else { return nil }
        return (index + 1, setup.count)
    }

    /// The last page's button. Done once a weight goal or today's daily goal
    /// exists, or the profile or latest weigh-in differs from when the goal
    /// pages first opened; otherwise Skip, because nothing would be kept.
    public static func finishTitle(
        hasWeightGoal: Bool, hasDailyGoal: Bool, profileChanged: Bool, weightChanged: Bool
    ) -> WelcomeFinish {
        hasWeightGoal || hasDailyGoal || profileChanged || weightChanged ? .done : .skip
    }

    /// Whether Skip Setup, and the last page's Skip, ask before closing the
    /// welcome, and about what. They ask only when a number field on the page
    /// in view (`step`; `nil` on the first) holds a typed value that isn't
    /// saved yet, because skipping throws it away. Otherwise nothing would be
    /// lost, and the welcome closes at once.
    public static func skipConfirmation(on step: WelcomeStep?, hasTypedValue: Bool) -> WelcomeSkipConfirmation? {
        guard hasTypedValue else { return nil }
        switch step {
        case .profile: return .profile
        case .weightGoal: return .goals
        case .intro, .appleHealth, .units, nil: return nil
        }
    }

    /// What saving the welcome's Current Weight does. `typed` and `prefilled`
    /// are the values as the field shows them (rounded to its precision, in
    /// the user's unit), so an untouched prefill never logs. `loggedThisVisit`
    /// is whether this visit already logged a weigh-in, which is then corrected.
    public static func currentWeightAction(
        typed: Double?, prefilled: Double?, loggedThisVisit: Bool
    ) -> WelcomeWeightAction {
        guard let typed, typed > 0, typed != prefilled else { return .none }
        return loggedThisVisit ? .correct : .log
    }

    /// The page after `step`, or `nil` after the last one (which finishes the
    /// welcome) or when `step` isn't in the list.
    public static func step(after step: WelcomeStep, in steps: [WelcomeStep]) -> WelcomeStep? {
        guard let index = steps.firstIndex(of: step), index + 1 < steps.count else {
            return nil
        }
        return steps[index + 1]
    }

    /// The settings after the welcome closes, however it closes. `showTips` is
    /// the Show Tips toggle, which starts from the current tips state.
    public static func finished(_ settings: OnboardingSettings, showTips: Bool) -> OnboardingSettings {
        var result = settings
        result.welcomeSeen = true
        result.tipsOff = !showTips
        result.iCloudCheckStarted = false
        return result
    }

    /// The settings after Show Tips is switched off.
    public static func tipsTurnedOff(_ settings: OnboardingSettings) -> OnboardingSettings {
        var result = settings
        result.tipsOff = true
        return result
    }

    /// The settings after Show Tips is switched on. The tip generation is
    /// kept, so tips already closed stay closed (`shownAgain` is what makes
    /// them new).
    public static func tipsTurnedOn(_ settings: OnboardingSettings) -> OnboardingSettings {
        var result = settings
        result.tipsOff = false
        return result
    }

    /// The settings after Show Welcome and Tips Again: the welcome is unseen,
    /// tips are on, and every tip is new.
    public static func shownAgain(_ settings: OnboardingSettings) -> OnboardingSettings {
        OnboardingSettings(
            welcomeSeen: false, tipsOff: false, tipGeneration: settings.tipGeneration + 1,
            notesSeenThrough: settings.notesSeenThrough)
    }

    /// The notes to show once after an update: every release since the
    /// version last seen, up to the running one. Empty when the welcome is
    /// still to come: a new user has no use for what changed. A device set up
    /// before notes existed doesn't know its last version, so it gets only
    /// the running one's.
    public static func whatsNew(
        _ settings: OnboardingSettings, version: String, releases: [ReleaseNotes]
    ) -> [ReleaseNotes] {
        guard settings.welcomeSeen, let current = ReleaseVersion(version) else { return [] }
        let seen = settings.notesSeenThrough.flatMap(ReleaseVersion.init)
        return releases.filter { release in
            guard let version = ReleaseVersion(release.version) else { return false }
            if let seen { return version > seen && version <= current }
            return version == current
        }
    }

    /// The settings once `version`'s notes were seen or don't apply. Going
    /// back to an older version never makes newer notes unseen.
    public static func notesSeen(_ settings: OnboardingSettings, version: String) -> OnboardingSettings {
        guard let current = ReleaseVersion(version) else { return settings }
        if let seen = settings.notesSeenThrough.flatMap(ReleaseVersion.init), seen >= current { return settings }
        var result = settings
        result.notesSeenThrough = version
        return result
    }

    /// The launch state under UI testing. The stored state is ignored: the
    /// welcome counts as seen, tips are off and `version`'s notes count as
    /// seen, unless the test asks for them. Asking for the notes shows every
    /// release's, so the test doesn't depend on what the newest one has.
    public static func uiTestLaunch(
        showWelcome: Bool, showTips: Bool, showWhatsNew: Bool = false, version: String? = nil
    ) -> OnboardingSettings {
        OnboardingSettings(
            welcomeSeen: !showWelcome, tipsOff: !showTips, tipGeneration: 0,
            notesSeenThrough: showWhatsNew ? "0" : version)
    }
}
