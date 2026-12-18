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
            == [.intro, .appleHealth, .units, .profile, .weightGoal])
        #expect(OnboardingRules.steps(healthAvailable: true, healthConnected: true)
            == [.intro, .units, .profile, .weightGoal])
        #expect(OnboardingRules.steps(healthAvailable: false, healthConnected: false)
            == [.intro, .units, .profile, .weightGoal])
    }

    @Test func progressCountsSetupPagesOnly() {
        let withHealth = OnboardingRules.steps(healthAvailable: true, healthConnected: false)
        #expect(OnboardingRules.progress(of: .intro, in: withHealth) == nil)
        #expect(OnboardingRules.progress(of: .appleHealth, in: withHealth).map { [$0.number, $0.total] } == [1, 4])
        #expect(OnboardingRules.progress(of: .weightGoal, in: withHealth).map { [$0.number, $0.total] } == [4, 4])

        let mac = OnboardingRules.steps(healthAvailable: false, healthConnected: false)
        #expect(OnboardingRules.progress(of: .units, in: mac).map { [$0.number, $0.total] } == [1, 3])
        #expect(OnboardingRules.progress(of: .profile, in: mac).map { [$0.number, $0.total] } == [2, 3])
        #expect(OnboardingRules.progress(of: .weightGoal, in: mac).map { [$0.number, $0.total] } == [3, 3])
        #expect(OnboardingRules.progress(of: .appleHealth, in: mac) == nil)
    }

    @Test func finishTitleIsSkipUntilSomethingWasEntered() {
        #expect(OnboardingRules.finishTitle(
            hasWeightGoal: false, hasDailyGoal: false, profileChanged: false, weightChanged: false) == .skip)
        #expect(OnboardingRules.finishTitle(
            hasWeightGoal: true, hasDailyGoal: false, profileChanged: false, weightChanged: false) == .done)
        #expect(OnboardingRules.finishTitle(
            hasWeightGoal: false, hasDailyGoal: true, profileChanged: false, weightChanged: false) == .done)
        #expect(OnboardingRules.finishTitle(
            hasWeightGoal: false, hasDailyGoal: false, profileChanged: true, weightChanged: false) == .done)
        #expect(OnboardingRules.finishTitle(
            hasWeightGoal: false, hasDailyGoal: false, profileChanged: false, weightChanged: true) == .done)
    }

    @Test func currentWeightLogsOnceThenCorrects() {
        // Nothing typed, nonsense, or the prefill left as it is: nothing to save.
        #expect(OnboardingRules.currentWeightAction(typed: nil, prefilled: 84.2, loggedThisVisit: false) == .none)
        #expect(OnboardingRules.currentWeightAction(typed: 0, prefilled: nil, loggedThisVisit: false) == .none)
        #expect(OnboardingRules.currentWeightAction(typed: -3, prefilled: nil, loggedThisVisit: true) == .none)
        #expect(OnboardingRules.currentWeightAction(typed: 84.2, prefilled: 84.2, loggedThisVisit: false) == .none)
        // A new or changed value logs; once this visit logged, it corrects that entry.
        #expect(OnboardingRules.currentWeightAction(typed: 84.2, prefilled: nil, loggedThisVisit: false) == .log)
        #expect(OnboardingRules.currentWeightAction(typed: 83.9, prefilled: 84.2, loggedThisVisit: false) == .log)
        #expect(OnboardingRules.currentWeightAction(typed: 83.5, prefilled: 83.9, loggedThisVisit: true) == .correct)
        #expect(OnboardingRules.currentWeightAction(typed: 83.9, prefilled: 83.9, loggedThisVisit: true) == .none)
    }

    @Test func nextStepEndsWithNil() {
        let steps = OnboardingRules.steps(healthAvailable: true, healthConnected: false)
        #expect(OnboardingRules.step(after: .intro, in: steps) == .appleHealth)
        #expect(OnboardingRules.step(after: .units, in: steps) == .profile)
        #expect(OnboardingRules.step(after: .profile, in: steps) == .weightGoal)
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
