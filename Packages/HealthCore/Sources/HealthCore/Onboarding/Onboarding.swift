import Foundation

// The welcome and screen tips: what to show, in what order, and what each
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

    public init(welcomeSeen: Bool = false, tipsOff: Bool = false, tipGeneration: Int = 0) {
        self.welcomeSeen = welcomeSeen
        self.tipsOff = tipsOff
        self.tipGeneration = tipGeneration
    }

    private enum CodingKeys: String, CodingKey {
        case welcomeSeen, tipsOff, tipGeneration
    }

    /// Missing keys take their defaults, so a later field never makes the
    /// stored value unreadable.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        welcomeSeen = try container.decodeIfPresent(Bool.self, forKey: .welcomeSeen) ?? false
        tipsOff = try container.decodeIfPresent(Bool.self, forKey: .tipsOff) ?? false
        tipGeneration = try container.decodeIfPresent(Int.self, forKey: .tipGeneration) ?? 0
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
    /// Whether an import from iCloud has finished successfully and had time to
    /// be saved. A failed import (offline) doesn't count.
    public var importFinished: Bool
    /// Whether the store already holds the user's data.
    public var hasUserData: Bool
    /// Whether the time limit passed or the user chose Set Up Now.
    public var stoppedWaiting: Bool
    public var healthAvailable: Bool
    public var healthConnected: Bool

    public init(
        syncs: Bool, account: ICloudAccount, importFinished: Bool, hasUserData: Bool,
        stoppedWaiting: Bool, healthAvailable: Bool, healthConnected: Bool
    ) {
        self.syncs = syncs
        self.account = account
        self.importFinished = importFinished
        self.hasUserData = hasUserData
        self.stoppedWaiting = stoppedWaiting
        self.healthAvailable = healthAvailable
        self.healthConnected = healthConnected
    }
}

/// The onboarding decisions.
public enum OnboardingRules {
    /// Whether to open the welcome at launch.
    public static func showsWelcome(_ settings: OnboardingSettings) -> Bool {
        !settings.welcomeSeen
    }

    /// What a launch shows. Show Welcome and Tips Again (a tip generation above
    /// zero) asks for the whole welcome, so it never checks iCloud. Otherwise
    /// the user's data, once there, wins over every reason to set up again.
    public static func launch(_ settings: OnboardingSettings, facts: WelcomeLaunchFacts) -> WelcomeLaunch {
        if settings.welcomeSeen { return .none }
        if settings.tipGeneration > 0 || !facts.syncs { return .full }
        if facts.hasUserData {
            return facts.healthAvailable && !facts.healthConnected ? .appleHealthOnly : .none
        }
        if facts.stoppedWaiting || facts.account == .unavailable || facts.importFinished {
            return .full
        }
        return .checkingICloud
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
            welcomeSeen: false, tipsOff: false, tipGeneration: settings.tipGeneration + 1)
    }

    /// The launch state under UI testing. The stored state is ignored: the
    /// welcome counts as seen and tips are off, unless the test asks for them.
    public static func uiTestLaunch(showWelcome: Bool, showTips: Bool) -> OnboardingSettings {
        OnboardingSettings(welcomeSeen: !showWelcome, tipsOff: !showTips, tipGeneration: 0)
    }
}
