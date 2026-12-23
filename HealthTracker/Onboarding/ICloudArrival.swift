import CoreData
import Foundation
import HealthCore
import HealthStore
import Network
import SwiftData

/// Watches another device's data arrive from iCloud on a first launch, so
/// `Onboarding` can skip the welcome, or offer the data while it is open. It
/// only gathers facts; HealthCore's `ICloudDownload` and `OnboardingRules`
/// decide.
///
/// It exists only while a first launch needs it (`make`), and `Onboarding`
/// stops it once the decision is final. SwiftData has no "sync finished"
/// signal, so it compares what iCloud holds (`ICloudContents`) with what the
/// store has. If they never match, or iCloud won't say, the import events of
/// the Core Data mirroring underneath SwiftData tell when it's over.
@MainActor
final class ICloudArrival {
    /// Launch argument that, with `AppStore.uiTestingArgument` and
    /// `-show-welcome YES`, checks a scripted iCloud, such as
    /// `-icloud-check arrives`. UI tests never touch the real one.
    nonisolated static let scriptArgument = "-icloud-check"

    /// What a scripted iCloud does. Each starts with the account available,
    /// and its clock once the check is on screen.
    enum Script: String {
        /// iCloud holds a weight, a profile and a goal. The weight, an old
        /// one, arrives after about 2 seconds and the rest after 8.
        case arrives
        /// iCloud says it is empty after about 2 seconds.
        case none
        /// Nothing happens.
        case waiting
        /// Nothing happens, and it has already taken more than a minute.
        case slow
        /// Nothing happens, because the device is offline.
        case offline
        /// The same data as `arrives`, about 2 seconds after the user saves
        /// something in the welcome.
        case late
    }

    // MARK: Facts

    private(set) var account: ICloudAccount = .unknown
    /// Whether the store holds the user's data, leaving out what the welcome
    /// wrote here.
    private(set) var hasUserData = false
    /// Whether it did before this launch's check.
    private(set) var hadUserDataBefore = false
    private(set) var setUpNow = false
    private(set) var isOffline = false
    private var download: ICloudDownload

    var downloadFinished: Bool { download.isFinished }
    var downloadStalled: Bool { download.hasStalled }
    var note: ICloudCheckNote? {
        ICloudCheckNote.note(isOffline: isOffline, waited: script == .slow ? .infinity : now)
    }

    /// Keeps what the welcome writes apart from what arrives.
    private(set) var hold: SetupHold?

    /// Called on every change that may alter the decision, with the facts
    /// already up to date.
    var onChange: (() -> Void)?
    /// Whether Apple Health is connected on this device. Weights from Health
    /// may then be this device's own import rather than iCloud's.
    var healthConnected: () -> Bool = { false }

    // MARK: Internals

    /// How often it looks at the store while waiting.
    private static let lookInterval: Duration = .seconds(2)

    private let script: Script?
    private(set) var container: ModelContainer?
    private var isStopped = false
    private var observers: [any NSObjectProtocol] = []
    /// What runs while the app is in the foreground.
    private var tasks: [Task<Void, Never>] = []
    private var scriptTask: Task<Void, Never>?

    /// Seconds in the foreground: `elapsed` before `resumedAt`, then since.
    private var elapsed: TimeInterval = 0
    private var resumedAt: SuspendingClock.Instant?
    private var now: TimeInterval {
        elapsed + (resumedAt.map { $0.duration(to: .now) / .seconds(1) } ?? 0)
    }

    /// The watcher for this launch, already started, or `nil` when there is
    /// nothing to wait for: the welcome was seen, or Show Welcome and Tips
    /// Again asked for all of it, or this build has no iCloud. Call it before
    /// the container is created, so no import is missed.
    static func make(
        for settings: OnboardingSettings,
        arguments: [String] = ProcessInfo.processInfo.arguments
    ) -> ICloudArrival? {
        guard !settings.welcomeSeen, settings.tipGeneration == 0 else { return nil }
        let arrival: ICloudArrival
        if arguments.contains(AppStore.uiTestingArgument) {
            guard let index = arguments.firstIndex(of: scriptArgument),
                  let script = arguments.dropFirst(index + 1).first.flatMap(Script.init)
            else { return nil }
            arrival = ICloudArrival(script: script, settleTime: 1)
        } else {
            guard AppStore.isCloudKitBuild else { return nil }
            arrival = ICloudArrival(script: nil)
        }
        arrival.start()
        return arrival
    }

    /// `script` is `nil` for the real iCloud.
    init(script: Script?, settleTime: TimeInterval = 10, stallTime: TimeInterval = 600) {
        self.script = script
        download = ICloudDownload(settleTime: settleTime, stallTime: stallTime)
        if script != nil { account = .available }
        isOffline = script == .offline
    }

    /// Gives it the store to look in, and looks. `checkStarted` is whether an
    /// earlier launch began the check: data already here may then be only
    /// part of it. `defaults` keeps what an unfinished welcome wrote.
    func use(_ container: ModelContainer, checkStarted: Bool = false, defaults: UserDefaults = .standard) {
        self.container = container
        let hold = SetupHold(container, records: Self.loadRecords(from: defaults), save: Self.recordSaver(defaults))
        self.hold = hold
        lookAtStore()
        hadUserDataBefore = hasUserData && !checkStarted
        // Quit in the middle of a welcome that had saved something: it goes on.
        setUpNow = (try? hold.hasRecords(in: ModelContext(container))) ?? false
    }

    /// Set Up Now.
    func stopWaiting() {
        guard !isStopped else { return }
        setUpNow = true
        onChange?()
    }

    /// The whole welcome is open: what it writes is kept apart from now on.
    func setupBegan() {
        download.setupBegan()
        hold?.begin()
    }

    /// Stops watching for good.
    func stop() {
        pause()
        isStopped = true
        onChange = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        scriptTask?.cancel()
        scriptTask = nil
    }

    /// The app is in the foreground: the clock runs and iCloud is asked.
    func resume() {
        guard !isStopped, resumedAt == nil else { return }
        resumedAt = .now
        download.resumed(at: now)
        tasks = [Task { [weak self] in
            while !Task.isCancelled {
                self?.look()
                try? await Task.sleep(for: Self.lookInterval)
            }
        }]
        guard script == nil else { return }
        tasks.append(Task { [weak self] in await self?.keepAskingICloud() })
        tasks.append(Task { [weak self] in
            for await path in NWPathMonitor() {
                self?.networkDidChange(isOffline: path.status == .unsatisfied)
            }
        })
    }

    /// The app is in the background, where nothing downloads for long.
    func pause() {
        elapsed = now
        resumedAt = nil
        tasks.forEach { $0.cancel() }
        tasks = []
    }

    // MARK: Watching

    private func start() {
        if script == nil { observeImports() }
        #if os(macOS)
        resume()
        #endif
    }

    private func observeImports() {
        // Core Data posts on its own threads, sometimes while the main thread
        // waits for the store. With `queue: .main` the poster would wait for
        // the main thread in turn, so hop without waiting.
        observers = [NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: nil
        ) { [weak self] notification in
            guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event,
                  event.type == .import
            else { return }
            let (id, ended, succeeded) = (event.identifier, event.endDate != nil, event.succeeded)
            Task { @MainActor [weak self] in
                if ended {
                    self?.importDidEnd(id, succeeded: succeeded)
                } else {
                    self?.importDidStart(id)
                }
            }
        }]
    }

    private var contents: ICloudContents?

    private func keepAskingICloud() async {
        let contents = contents ?? ICloudContents()
        self.contents = contents
        while !Task.isCancelled {
            var wait = ICloudDownload.askInterval(at: now)
            let account = await contents.account()
            guard !Task.isCancelled else { return }
            accountDidAnswer(account)
            if account == .available {
                let answer = await contents.refresh()
                guard !Task.isCancelled else { return }
                switch answer {
                case .holds(let counts): iCloudHolds(counts)
                case .tryLater(let seconds): wait = max(wait, seconds ?? 0)
                case .refused: iCloudRefused()
                }
            }
            try? await Task.sleep(for: .seconds(wait))
        }
    }

    private func accountDidAnswer(_ answer: ICloudAccount) {
        // Not knowing for a moment doesn't undo an answer.
        guard !isStopped, answer != .unknown, answer != account else { return }
        account = answer
        look()
    }

    private func networkDidChange(isOffline: Bool) {
        guard !isStopped else { return }
        self.isOffline = isOffline
        onChange?()
    }

    /// iCloud said how many records of each type it holds.
    func iCloudHolds(_ counts: [String: Int]) {
        guard !isStopped else { return }
        // First, so records that just arrived count as a change before it.
        lookAtStore()
        download.iCloudHolds(counts, at: now)
        onChange?()
    }

    func iCloudRefused() {
        guard !isStopped else { return }
        download.iCloudRefused(at: now)
        look()
    }

    func importDidStart(_ id: UUID) {
        guard !isStopped else { return }
        download.importStarted(id, at: now)
    }

    func importDidEnd(_ id: UUID, succeeded: Bool) {
        guard !isStopped else { return }
        download.importEnded(id, succeeded: succeeded, at: now)
        look()
    }

    /// Reads the store again and reports.
    func look() {
        guard !isStopped else { return }
        lookAtStore()
        onChange?()
    }

    /// Reads through a new context: one that already read the store could
    /// answer from before the import.
    private func lookAtStore() {
        guard let container else { return }
        let context = ModelContext(container)
        if let counts = try? UserData.countsByICloudType(in: context) {
            download.deviceHolds(counts, own: (try? hold?.countsByICloudType(in: context)) ?? [:], at: now)
        }
        if let exists = try? UserData.exists(
            in: context, besides: hold?.records ?? SetupHold.Records(), countingHealthWeights: !healthConnected()) {
            hasUserData = exists
        }
    }

    // MARK: What the welcome wrote

    private static func loadRecords(from defaults: UserDefaults) -> SetupHold.Records {
        defaults.data(forKey: PreferenceKey.welcomeRecords)
            .flatMap { try? JSONDecoder().decode(SetupHold.Records.self, from: $0) } ?? SetupHold.Records()
    }

    private static func recordSaver(_ defaults: UserDefaults) -> @Sendable (SetupHold.Records) -> Void {
        // `UserDefaults` is documented as thread-safe.
        nonisolated(unsafe) let defaults = defaults
        return { records in
            let data = records.isEmpty ? nil : try? JSONEncoder().encode(records)
            defaults.set(data, forKey: PreferenceKey.welcomeRecords)
        }
    }

    // MARK: UI tests

    /// The check is on screen, which starts the script.
    func checkDidAppear() {
        guard let script, scriptTask == nil, !isStopped else { return }
        scriptTask = Task { [weak self] in await self?.run(script) }
    }

    private func run(_ script: Script) async {
        switch script {
        case .waiting, .slow, .offline:
            return
        case .none:
            guard await wait(2) else { return }
            iCloudHolds([:])
        case .arrives:
            iCloudHolds(Self.sampleCounts)
            guard await wait(2) else { return }
            insertSampleWeight()
            iCloudHolds(Self.sampleCounts)
            guard await wait(6) else { return }
            insertSampleSetup()
            await settle()
        case .late:
            while hold?.records.isEmpty ?? true {
                guard await wait(0.5) else { return }
            }
            guard await wait(2) else { return }
            insertSampleWeight()
            insertSampleSetup()
            await settle()
        }
    }

    private func settle() async {
        look()
        for _ in 0..<3 {
            guard await wait(1) else { return }
            iCloudHolds(Self.sampleCounts)
        }
    }

    /// `false` once cancelled.
    private func wait(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled && !isStopped
    }

    private static let sampleCounts = ["CD_WeightEntry": 1, "CD_UserProfile": 1, "CD_WeightGoal": 1]

    // Saved underneath the main context, as an import saves them.

    private func insertSampleWeight() {
        guard let context = container.map({ ModelContext($0) }) else { return }
        WeightEntry.log(kilograms: 71.8, at: .now.addingTimeInterval(-26 * 3600), in: context)
        try? context.save()
    }

    /// What another device would have set up.
    private func insertSampleSetup() {
        guard let context = container.map({ ModelContext($0) }) else { return }
        let profile = BodyProfile(
            birthDate: Calendar.current.date(from: DateComponents(year: 1984, month: 5, day: 14)),
            sex: .female, heightCentimetres: 168)
        UserData.insertAsImported(profile, goalKilograms: 65, savedAt: .now.addingTimeInterval(-26 * 3600), in: context)
        try? context.save()
    }
}
