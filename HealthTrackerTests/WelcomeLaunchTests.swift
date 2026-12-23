import Foundation
import HealthCore
import HealthStore
import SwiftData
import Testing
@testable import HealthTracker

/// How `Onboarding` follows `ICloudArrival` on a first launch: what the
/// sheet shows, who may open it, and what is stored when. The decision itself
/// is HealthCore's (`OnboardingRulesTests`). The arrival is scripted to wait,
/// so nothing touches iCloud and each test reports its own changes.
@MainActor
struct WelcomeLaunchTests {
    private let defaults: UserDefaults
    private let container: ModelContainer
    private let arrival = ICloudArrival(script: .waiting, grace: .milliseconds(50))
    private let onboarding: Onboarding

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "WelcomeLaunchTests-\(UUID().uuidString)"))
        container = AppStore.makeContainer(.inMemory)
        onboarding = Onboarding(settings: OnboardingSettings(), defaults: defaults)
        arrival.use(container)
    }

    private func start(healthAvailable: Bool = false) {
        onboarding.decideLaunch(watching: arrival) { (healthAvailable, false) }
    }

    /// What the next launch would read.
    private var stored: OnboardingSettings? {
        defaults.data(forKey: PreferenceKey.onboarding).flatMap {
            try? JSONDecoder().decode(OnboardingSettings.self, from: $0)
        }
    }

    private func receiveWeight() throws {
        let context = ModelContext(container)
        WeightEntry.log(kilograms: 71.8, in: context)
        try context.save()
        arrival.storeDidChange()
    }

    @Test func oneWindowClaimsTheCheckAndItBecomesTheWelcome() {
        start()
        #expect(onboarding.launch == .checkingICloud)
        #expect(onboarding.claimWelcome())
        #expect(!onboarding.claimWelcome())

        onboarding.setUpNow()
        #expect(onboarding.launch == .full)
        // The open sheet moved on; no other window opens a second.
        #expect(!onboarding.welcomeRequested)
        #expect(stored == nil)

        onboarding.finishWelcome(showTips: false)
        #expect(stored == OnboardingSettings(welcomeSeen: true, tipsOff: true))
    }

    @Test func closingTheCheckRecordsNothingAndAsksAgain() {
        start()
        #expect(onboarding.claimWelcome())
        onboarding.finishWelcome(showTips: true)
        #expect(stored == nil)
        #expect(onboarding.welcomeRequested)
        #expect(onboarding.launch == .checkingICloud)
    }

    @Test func arrivingDataSkipsTheWelcomeAndKeepsTips() throws {
        start()
        #expect(onboarding.claimWelcome())
        onboarding.turnOffTips()
        try receiveWeight()
        #expect(onboarding.launch == WelcomeLaunch.none)
        #expect(stored == OnboardingSettings(welcomeSeen: true, tipsOff: true))
        // The sheet closing after that changes nothing.
        onboarding.finishWelcome(showTips: true)
        #expect(stored == OnboardingSettings(welcomeSeen: true, tipsOff: true))
        #expect(!onboarding.welcomeRequested)
    }

    @Test func arrivingDataLeavesAppleHealthWhereItIsAvailable() throws {
        start(healthAvailable: true)
        try receiveWeight()
        #expect(onboarding.launch == .appleHealthOnly)
        #expect(onboarding.claimWelcome())
        #expect(stored == nil)
        onboarding.finishWelcome(showTips: true)
        #expect(stored == OnboardingSettings(welcomeSeen: true))
    }

    @Test func dataAlreadyThereOpensNothing() throws {
        try receiveWeight()
        start()
        #expect(!onboarding.welcomeRequested)
        #expect(stored?.welcomeSeen == true)
    }

    @Test func anEmptyImportWaitsBeforeTheWholeWelcome() async throws {
        start()
        arrival.importDidEnd(UUID(), succeeded: true)
        #expect(onboarding.launch == .checkingICloud)
        let deadline = ContinuousClock.now + .seconds(10)
        while onboarding.launch == .checkingICloud, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(onboarding.launch == .full)
        // Too late to change the page.
        try receiveWeight()
        #expect(onboarding.launch == .full)
    }

    @Test func recordsSavedAfterTheirImportEventStillCount() async throws {
        start()
        arrival.importDidEnd(UUID(), succeeded: true)
        try receiveWeight()
        #expect(onboarding.launch == WelcomeLaunch.none)
        try await Task.sleep(for: .milliseconds(150))
        #expect(onboarding.launch == WelcomeLaunch.none)
    }

    @Test func anImportStillRunningHoldsBackTheWholeWelcome() async throws {
        start()
        let slow = UUID()
        arrival.importDidEnd(UUID(), succeeded: true)
        arrival.importDidStart(slow)
        // Well past the grace period.
        try await Task.sleep(for: .milliseconds(250))
        #expect(onboarding.launch == .checkingICloud)

        try receiveWeight()
        arrival.importDidEnd(slow, succeeded: true)
        #expect(onboarding.launch == WelcomeLaunch.none)
    }

    @Test func anImportStartHandledAfterItsEndDoesNotCount() async throws {
        start()
        let id = UUID()
        arrival.importDidEnd(id, succeeded: true)
        arrival.importDidStart(id)
        let deadline = ContinuousClock.now + .seconds(10)
        while onboarding.launch == .checkingICloud, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(onboarding.launch == .full)
    }

    @Test func aFailedImportAloneKeepsChecking() async throws {
        start()
        arrival.importDidEnd(UUID(), succeeded: false)
        try await Task.sleep(for: .milliseconds(250))
        #expect(onboarding.launch == .checkingICloud)
    }

    @Test func showingAgainDuringTheCheckShowsTheWholeWelcome() {
        start()
        #expect(onboarding.claimWelcome())
        onboarding.showWelcomeAndTipsAgain()
        #expect(onboarding.launch == .full)
        #expect(!onboarding.welcomeRequested)
    }

    @Test func watchesOnlyAnUnseenFirstLaunch() {
        // Without `-icloud-check`, a UI test never checks; nor does a launch
        // that has seen the welcome or asked for it again.
        let uiTest = ["HealthTracker", AppStore.uiTestingArgument, "YES"]
        let scripted = uiTest + [ICloudArrival.scriptArgument, "waiting"]
        #expect(ICloudArrival.make(for: OnboardingSettings(), arguments: uiTest) == nil)
        #expect(ICloudArrival.make(for: OnboardingSettings(), arguments: scripted) != nil)
        #expect(ICloudArrival.make(for: OnboardingSettings(welcomeSeen: true), arguments: scripted) == nil)
        #expect(ICloudArrival.make(for: OnboardingSettings(tipGeneration: 1), arguments: scripted) == nil)
        if !AppStore.isCloudKitBuild {
            #expect(ICloudArrival.make(for: OnboardingSettings(), arguments: ["HealthTracker"]) == nil)
        }
    }

    @Test func buildsWithoutICloudAndShowingAgainGetTheWholeWelcome() {
        onboarding.decideLaunch(watching: nil) { (true, false) }
        #expect(onboarding.launch == .full && onboarding.welcomeRequested)

        // Quit before the requested welcome opened: the next launch opens it.
        let again = Onboarding(settings: OnboardingSettings(tipGeneration: 1), defaults: defaults)
        again.decideLaunch(watching: nil) { (true, true) }
        #expect(again.launch == .full && again.welcomeRequested)
    }

    // MARK: What's New

    private func updated(from settings: OnboardingSettings) -> Onboarding {
        let notes = ReleaseNotes(version: "0.3.0", groups: [.init(kind: .new, notes: [.init(text: "Something")])])
        let onboarding = Onboarding(settings: settings, defaults: defaults, version: "0.3.0") { [notes] }
        onboarding.decideLaunch(watching: nil) { (false, false) }
        return onboarding
    }

    @Test func anUpdateShowsItsNotesOnceInOneWindow() {
        let updated = updated(from: OnboardingSettings(welcomeSeen: true, notesSeenThrough: "0.2.0"))
        #expect(updated.whatsNew.map(\.version) == ["0.3.0"])
        // Tips wait for the sheet, and quitting before it closes shows it again.
        #expect(!updated.showsTips)
        #expect(stored == nil)
        #expect(updated.claimWhatsNew())
        #expect(!updated.claimWhatsNew())

        updated.finishWhatsNew()
        #expect(updated.showsTips)
        #expect(!updated.claimWhatsNew())
        #expect(stored == OnboardingSettings(welcomeSeen: true, notesSeenThrough: "0.3.0"))
    }

    @Test func aNewUserGetsTheWelcomeAndNoNotes() {
        let new = updated(from: OnboardingSettings())
        #expect(new.whatsNew.isEmpty)
        #expect(!new.claimWhatsNew())
        #expect(new.claimWelcome())
        new.finishWelcome(showTips: true)
        #expect(stored == OnboardingSettings(welcomeSeen: true, notesSeenThrough: "0.3.0"))
    }

    @Test func theWelcomeGoesFirstWhenAskedFor() {
        let updated = updated(from: OnboardingSettings(welcomeSeen: true, notesSeenThrough: "0.2.0"))
        updated.showWelcomeAndTipsAgain()
        #expect(!updated.claimWhatsNew())
        #expect(updated.claimWelcome())
    }

    /// The app carries the changelog, so an update has something to show.
    @Test func theAppBundlesItsNotes() {
        #expect(ReleaseNotes.bundled().contains { $0.version == "0.2.0" })
    }
}
