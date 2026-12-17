import Foundation
import Testing
import HealthCore

struct OnboardingRulesTests {
    @Test func missingKeysDecodeToDefaultsAndValuesRoundTrip() throws {
        let decoder = JSONDecoder()
        let empty = try decoder.decode(OnboardingSettings.self, from: Data("{}".utf8))
        #expect(empty == OnboardingSettings())
        #expect(!empty.welcomeSeen && !empty.tipsOff && empty.tipGeneration == 0)

        let partial = try decoder.decode(
            OnboardingSettings.self, from: Data(#"{"tipsOff":true}"#.utf8))
        #expect(partial == OnboardingSettings(welcomeSeen: false, tipsOff: true, tipGeneration: 0))

        let settings = OnboardingSettings(welcomeSeen: true, tipsOff: true, tipGeneration: 3)
        let data = try JSONEncoder().encode(settings)
        #expect(try decoder.decode(OnboardingSettings.self, from: data) == settings)
    }

    @Test func welcomeAndTipsFollowTheStoredState() {
        #expect(OnboardingRules.showsWelcome(OnboardingSettings()))
        #expect(!OnboardingRules.showsWelcome(OnboardingSettings(welcomeSeen: true)))
        #expect(OnboardingRules.tipsOn(OnboardingSettings()))
        #expect(!OnboardingRules.tipsOn(OnboardingSettings(tipsOff: true)))
    }

    @Test func stepsDependOnTheDevice() {
        #expect(OnboardingRules.steps(healthAvailable: true, healthConnected: false)
            == [.intro, .appleHealth, .units, .weightGoal])
        #expect(OnboardingRules.steps(healthAvailable: true, healthConnected: true)
            == [.intro, .units, .weightGoal])
        #expect(OnboardingRules.steps(healthAvailable: false, healthConnected: false)
            == [.intro, .units, .weightGoal])
    }

    @Test func nextStepEndsWithNil() {
        let steps = OnboardingRules.steps(healthAvailable: true, healthConnected: false)
        #expect(OnboardingRules.step(after: .intro, in: steps) == .appleHealth)
        #expect(OnboardingRules.step(after: .units, in: steps) == .weightGoal)
        #expect(OnboardingRules.step(after: .weightGoal, in: steps) == nil)
        // A step that isn't in the list has no next step.
        let withoutHealth = OnboardingRules.steps(healthAvailable: false, healthConnected: false)
        #expect(OnboardingRules.step(after: .appleHealth, in: withoutHealth) == nil)
    }

    @Test func finishingTurningOffAndShowingAgain() {
        let start = OnboardingSettings(welcomeSeen: false, tipsOff: false, tipGeneration: 2)
        #expect(OnboardingRules.finished(start, showTips: true)
            == OnboardingSettings(welcomeSeen: true, tipsOff: false, tipGeneration: 2))
        #expect(OnboardingRules.finished(start, showTips: false)
            == OnboardingSettings(welcomeSeen: true, tipsOff: true, tipGeneration: 2))

        #expect(OnboardingRules.tipsTurnedOff(OnboardingSettings(welcomeSeen: true))
            == OnboardingSettings(welcomeSeen: true, tipsOff: true))

        // Turning tips back on keeps the generation, so closed tips stay closed.
        #expect(OnboardingRules.tipsTurnedOn(OnboardingSettings(welcomeSeen: true, tipsOff: true, tipGeneration: 2))
            == OnboardingSettings(welcomeSeen: true, tipsOff: false, tipGeneration: 2))

        let again = OnboardingRules.shownAgain(
            OnboardingSettings(welcomeSeen: true, tipsOff: true, tipGeneration: 2))
        #expect(again == OnboardingSettings(welcomeSeen: false, tipsOff: false, tipGeneration: 3))
    }

    @Test func uiTestLaunchIgnoresStoredState() {
        #expect(OnboardingRules.uiTestLaunch(showWelcome: false, showTips: false)
            == OnboardingSettings(welcomeSeen: true, tipsOff: true, tipGeneration: 0))
        #expect(OnboardingRules.uiTestLaunch(showWelcome: true, showTips: false).welcomeSeen == false)
        #expect(OnboardingRules.uiTestLaunch(showWelcome: false, showTips: true).tipsOff == false)
    }
}
