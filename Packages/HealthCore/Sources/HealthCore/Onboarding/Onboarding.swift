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
    case weightGoal
}

/// The onboarding decisions.
public enum OnboardingRules {
    /// Whether to open the welcome at launch.
    public static func showsWelcome(_ settings: OnboardingSettings) -> Bool {
        !settings.welcomeSeen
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
        steps.append(contentsOf: [.units, .weightGoal])
        return steps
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
