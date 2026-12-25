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
    private let arrival = ICloudArrival(script: .waiting, settleTime: 0)
    private let onboarding: Onboarding

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "WelcomeLaunchTests-\(UUID().uuidString)"))
        container = AppStore.makeContainer(.inMemory)
        onboarding = Onboarding(settings: OnboardingSettings(), defaults: defaults)
        arrival.use(container, defaults: defaults)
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

    /// What another device put in iCloud.
    private let everything = ["CD_WeightEntry": 1, "CD_UserProfile": 1]

    private func receiveWeight() throws {
        let context = ModelContext(container)
        WeightEntry.log(kilograms: 71.8, in: context)
        try context.save()
        arrival.look()
    }

    private func receiveProfile() throws {
        let context = ModelContext(container)
        UserData.insertAsImported(
            BodyProfile(heightCentimetres: 168), goalKilograms: 65, savedAt: Date(timeIntervalSince1970: 1_700_000_000), in: context)
        try context.save()
        arrival.look()
    }

    /// Everything arrives and iCloud says there's no more.
    private func receiveEverything() throws {
        try receiveWeight()
        try receiveProfile()
        arrival.iCloudHolds(everything)
    }

    private func typeHeight() throws {
        let context = container.mainContext
        context.edit(undoManager: nil) { try? UserProfile.update(in: context) { $0.heightCentimetres = 180 } }
    }

    private var height: Double? {
        get throws { try UserProfile.bodyProfile(in: ModelContext(container)).heightCentimetres }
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
        #expect(stored?.welcomeSeen == false)

        onboarding.finishWelcome(showTips: false)
        #expect(stored == OnboardingSettings(welcomeSeen: true, tipsOff: true))
    }

    @Test func closingTheCheckAsksAgain() {
        start()
        #expect(onboarding.claimWelcome())
        onboarding.finishWelcome(showTips: true)
        #expect(stored == OnboardingSettings(iCloudCheckStarted: true))
        #expect(onboarding.welcomeRequested)
        #expect(onboarding.launch == .checkingICloud)
    }

    @Test func arrivingDataSkipsTheWelcomeAndKeepsTips() throws {
        start()
        #expect(onboarding.claimWelcome())
        onboarding.turnOffTips()
        try receiveEverything()
        #expect(onboarding.launch == WelcomeLaunch.none)
        #expect(stored == OnboardingSettings(welcomeSeen: true, tipsOff: true))
        // The sheet closing after that changes nothing.
        onboarding.finishWelcome(showTips: true)
        #expect(stored == OnboardingSettings(welcomeSeen: true, tipsOff: true))
        #expect(!onboarding.welcomeRequested)
    }

    @Test func arrivingDataLeavesAppleHealthWhereItIsAvailable() throws {
        start(healthAvailable: true)
        try receiveEverything()
        #expect(onboarding.launch == .appleHealthOnly)
        #expect(onboarding.claimWelcome())
        #expect(stored?.welcomeSeen == false)
        onboarding.finishWelcome(showTips: true)
        #expect(stored == OnboardingSettings(welcomeSeen: true))
    }

    /// The check closed at the first record, minutes before the rest.
    @Test func oneEarlyRecordKeepsTheCheckOpen() throws {
        start()
        arrival.iCloudHolds(everything)
        try receiveWeight()
        arrival.importDidEnd(UUID(), succeeded: true)
        arrival.iCloudHolds(everything)
        #expect(onboarding.launch == .checkingICloud)

        try receiveProfile()
        arrival.iCloudHolds(everything)
        #expect(onboarding.launch == WelcomeLaunch.none)
    }

    /// One record in iCloud never imports: the rest still ends the check, or
    /// is offered.
    @Test(arguments: [true, false]) func aRecordThatNeverArrivesStillEndsTheWait(settingUp: Bool) throws {
        let arrival = ICloudArrival(script: .waiting, settleTime: 0, stallTime: 0)
        arrival.use(container, defaults: defaults)
        onboarding.decideLaunch(watching: arrival) { (false, false) }
        arrival.importDidEnd(UUID(), succeeded: true)
        arrival.iCloudHolds(["CD_WeightEntry": 2, "CD_UserProfile": 1])
        #expect(onboarding.launch == .checkingICloud)
        if settingUp { onboarding.setUpNow() }
        try receiveWeight()
        try receiveProfile()
        arrival.iCloudHolds(["CD_WeightEntry": 2, "CD_UserProfile": 1])
        #expect(onboarding.launch == (settingUp ? .full : WelcomeLaunch.none))
        #expect(onboarding.offersSyncedData == settingUp)
    }

    @Test func dataFromBeforeAnyCheckOpensNothing() throws {
        try receiveWeight()
        arrival.use(container, defaults: defaults)
        start()
        #expect(!onboarding.welcomeRequested)
        #expect(stored?.welcomeSeen == true)
    }

    @Test func quittingWithPartOfTheDataChecksAgain() throws {
        try receiveWeight()
        arrival.use(container, checkStarted: true, defaults: defaults)
        start()
        #expect(onboarding.launch == .checkingICloud)
        #expect(onboarding.welcomeRequested)
    }

    @Test func anEmptyICloudOpensTheWholeWelcome() {
        start()
        arrival.importDidEnd(UUID(), succeeded: true)
        #expect(onboarding.launch == .checkingICloud, "An import that brought nothing isn’t an answer")
        arrival.iCloudHolds([:])
        #expect(onboarding.launch == .full)
    }

    // MARK: Data arriving during the welcome

    @Test func usingTheDataFromICloudDropsWhatWasTyped() throws {
        start(healthAvailable: true)
        #expect(onboarding.claimWelcome())
        arrival.iCloudHolds(everything)
        onboarding.setUpNow()
        try typeHeight()
        #expect(!onboarding.offersSyncedData)
        try receiveWeight()
        arrival.iCloudHolds(everything)
        #expect(!onboarding.offersSyncedData, "Not all of it is here")
        try receiveProfile()
        // Typed again after it landed, before the answer.
        try typeHeight()
        arrival.iCloudHolds(everything)
        #expect(onboarding.offersSyncedData)
        #expect(onboarding.launch == .full)
        #expect(try height == 180)
        // The typed profile reaches iCloud while the question is up.
        arrival.iCloudHolds(["CD_WeightEntry": 1, "CD_UserProfile": 3])
        #expect(onboarding.offersSyncedData)

        onboarding.useSyncedData()
        #expect(try height == 168)
        #expect(!onboarding.offersSyncedData)
        #expect(onboarding.launch == .appleHealthOnly)
        #expect(!onboarding.welcomeRequested)
        #expect(defaults.data(forKey: PreferenceKey.welcomeRecords) == nil)
    }

    @Test func usingItWithNothingLeftToShowFinishesTheWelcome() throws {
        start()
        onboarding.setUpNow()
        try receiveEverything()
        onboarding.useSyncedData()
        #expect(onboarding.launch == WelcomeLaunch.none)
        #expect(stored == OnboardingSettings(welcomeSeen: true))
    }

    @Test func continuingSetupKeepsWhatWasTypedAndAsksOnce() throws {
        start()
        #expect(onboarding.claimWelcome())
        onboarding.setUpNow()
        try typeHeight()
        try receiveEverything()
        #expect(onboarding.offersSyncedData)
        onboarding.keepSettingUp()
        #expect(!onboarding.offersSyncedData)
        #expect(onboarding.launch == .full)
        #expect(try height == 180)
        arrival.iCloudHolds(everything)
        #expect(!onboarding.offersSyncedData)
    }

    @Test func aWelcomeLeftHalfDoneGoesOnAndStillOffers() throws {
        start()
        onboarding.setUpNow()
        try typeHeight()

        // The next launch.
        let nextArrival = ICloudArrival(script: .waiting, settleTime: 0)
        nextArrival.use(container, checkStarted: true, defaults: defaults)
        let next = Onboarding(settings: try #require(stored), defaults: defaults)
        next.decideLaunch(watching: nextArrival) { (false, false) }
        #expect(next.launch == .full)
        #expect(!next.offersSyncedData)
        try receiveEverything()
        nextArrival.iCloudHolds(everything)
        #expect(next.offersSyncedData)
        next.useSyncedData()
        #expect(try height == 168)
    }

    @Test func unitsChosenInTheWelcomeWaitForTheAnswer() throws {
        start()
        let cloud = FakeCloudStore()
        let mirror = PreferenceMirror(local: defaults, cloud: cloud)
        mirror.start()
        onboarding.preferenceMirror = mirror
        onboarding.setUpNow()
        defaults.set("kJ", forKey: PreferenceKey.energyUnit)
        #expect(cloud.writes.isEmpty)
        try receiveEverything()
        onboarding.useSyncedData()
        #expect(cloud.writes.isEmpty)
        #expect(defaults.string(forKey: PreferenceKey.energyUnit) == nil)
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
