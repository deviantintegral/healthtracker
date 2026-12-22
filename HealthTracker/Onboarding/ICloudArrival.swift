import CloudKit
import CoreData
import Foundation
import HealthCore
import HealthStore
import SwiftData

/// Watches for another device's data arriving from iCloud on a first launch,
/// so `Onboarding` can skip the welcome. It only gathers facts;
/// `OnboardingRules.launch` decides.
///
/// It exists only while a first launch needs it (`make`), and `Onboarding`
/// stops it once the decision is final. SwiftData has no "sync finished"
/// signal, so this listens to the Core Data mirroring underneath it.
@MainActor
final class ICloudArrival {
    /// Launch argument that, with `AppStore.uiTestingArgument` and
    /// `-show-welcome YES`, checks a scripted iCloud: `-icloud-check arrives`,
    /// `none` or `waiting`. UI tests never touch the real one.
    nonisolated static let scriptArgument = "-icloud-check"

    /// What a scripted iCloud does. Each starts with the account available.
    enum Script: String {
        /// A profile and a weight arrive after about 2 seconds.
        case arrives
        /// An import that brought nothing finishes after about 2 seconds.
        case none
        /// Nothing happens, and there is no time limit.
        case waiting
    }

    // MARK: Facts

    private(set) var account: ICloudAccount = .unknown
    private(set) var importFinished = false
    private(set) var hasUserData = false
    private(set) var stoppedWaiting = false

    /// Called on every change that may alter the decision, with the facts
    /// already up to date.
    var onChange: (() -> Void)?

    // MARK: Internals

    /// How long the check may take, counting only time in the foreground.
    private static let timeLimit: Duration = .seconds(60)

    private let script: Script?
    /// How long after an import that brought nothing to look once more: the
    /// event and the saved records can come in either order.
    private let grace: Duration
    private var container: ModelContainer?
    private var isStopped = false
    private var observers: [any NSObjectProtocol] = []
    private var tasks: [Task<Void, Never>] = []
    private var graceTask: Task<Void, Never>?
    /// Imports that started and haven't ended: iCloud isn't empty until they do.
    private var runningImports: Set<UUID> = []
    /// Each event hops to the main actor by itself, so an import's end can be
    /// handled before its start, which must then not count as running.
    private var endedImports: Set<UUID> = []
    private var anImportSucceeded = false
    private var timeLimitTask: Task<Void, Never>?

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
            arrival = ICloudArrival(script: script)
        } else {
            guard AppStore.isCloudKitBuild else { return nil }
            arrival = ICloudArrival(script: nil)
        }
        arrival.start()
        return arrival
    }

    /// `script` is `nil` for the real iCloud.
    init(script: Script?, grace: Duration = .seconds(5)) {
        self.script = script
        self.grace = grace
    }

    /// Gives it the store to look in, and looks: data may already be there.
    func use(_ container: ModelContainer) {
        self.container = container
        lookForUserData()
    }

    /// Set Up Now, or the time limit.
    func stopWaiting() {
        guard !isStopped else { return }
        stoppedWaiting = true
        changed()
    }

    /// Stops watching for good.
    func stop() {
        isStopped = true
        onChange = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        tasks.forEach { $0.cancel() }
        tasks = []
        graceTask?.cancel()
        graceTask = nil
        stopTimeLimit()
    }

    /// Starts the time limit from the beginning. On iPhone and iPad the app
    /// calls it when it becomes active: the import can't go on while the app
    /// is suspended, but the clock would.
    func startTimeLimit() {
        guard !isStopped, script == nil else { return }
        timeLimitTask?.cancel()
        timeLimitTask = Task { [weak self] in
            try? await Task.sleep(for: Self.timeLimit)
            guard !Task.isCancelled else { return }
            self?.stopWaiting()
        }
    }

    /// The app went to the background.
    func stopTimeLimit() {
        timeLimitTask?.cancel()
        timeLimitTask = nil
    }

    // MARK: Watching

    private func start() {
        if let script {
            run(script)
            return
        }
        // Core Data posts both on its own threads, sometimes while the main
        // thread waits for the store. With `queue: .main` the poster would
        // wait for the main thread in turn, so hop without waiting.
        observers = [
            NotificationCenter.default.addObserver(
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
            },
            NotificationCenter.default.addObserver(
                forName: .NSPersistentStoreRemoteChange, object: nil, queue: nil
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.storeDidChange() }
            },
        ]
        tasks = [
            Task { [weak self] in
                let account = await Self.accountStatus()
                self?.accountDidAnswer(account)
            },
        ]
        #if os(macOS)
        startTimeLimit()
        #endif
    }

    private nonisolated static func accountStatus() async -> ICloudAccount {
        let container = CKContainer(identifier: HealthStoreContainer.cloudKitContainerIdentifier)
        guard let status = try? await container.accountStatus() else { return .unknown }
        switch status {
        case .available: return .available
        case .noAccount, .restricted: return .unavailable
        case .couldNotDetermine, .temporarilyUnavailable: return .unknown
        @unknown default: return .unavailable
        }
    }

    private func accountDidAnswer(_ account: ICloudAccount) {
        guard !isStopped else { return }
        self.account = account
        changed()
    }

    /// The store changed underneath the app: an import saved something.
    func storeDidChange() {
        guard !isStopped else { return }
        changed()
    }

    /// An import started, so an earlier empty one doesn't mean there's no data.
    func importDidStart(_ id: UUID) {
        guard !isStopped, !endedImports.contains(id) else { return }
        runningImports.insert(id)
        graceTask?.cancel()
        graceTask = nil
    }

    /// An import ended. Unless it brought data, waits a little once none is
    /// running and looks again before counting iCloud as empty. A failed
    /// import (offline) says nothing about the data, so if none has succeeded
    /// the time limit decides.
    func importDidEnd(_ id: UUID, succeeded: Bool) {
        guard !isStopped else { return }
        runningImports.remove(id)
        endedImports.insert(id)
        if succeeded { anImportSucceeded = true }
        changed()
        // `changed` stops this when the data was there.
        guard !isStopped, anImportSucceeded, runningImports.isEmpty else { return }
        graceTask?.cancel()
        graceTask = Task { [weak self, grace] in
            try? await Task.sleep(for: grace)
            guard !Task.isCancelled, let self else { return }
            importFinished = true
            changed()
        }
    }

    private func changed() {
        lookForUserData()
        onChange?()
    }

    /// Reads the store through a new context: one that already read it could
    /// answer from before the import.
    private func lookForUserData() {
        guard !hasUserData, let container else { return }
        hasUserData = (try? UserData.exists(in: ModelContext(container))) ?? false
    }

    // MARK: UI tests

    private func run(_ script: Script) {
        account = .available
        guard script != .waiting else { return }
        tasks = [Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            if script == .arrives {
                insertSampleArrival()
                storeDidChange()
            } else {
                importFinished = true
                changed()
            }
        }]
    }

    /// What another device would have set up.
    private func insertSampleArrival() {
        guard let context = container?.mainContext else { return }
        try? context.edit(undoManager: nil) {
            try UserProfile.update(in: context) {
                $0.birthDate = Calendar.current.date(from: DateComponents(year: 1984, month: 5, day: 14))
                $0.sex = .female
                $0.heightCentimetres = 168
            }
            WeightEntry.log(kilograms: 71.8, at: .now.addingTimeInterval(-26 * 3600), in: context)
        }
    }
}
