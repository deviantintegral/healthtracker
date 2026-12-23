#if os(iOS)
import Foundation
import HealthCore
import HealthStore
import HealthSync
import Observation
import os
import SwiftData

/// Owns the Health sync engine on iPhone and iPad: connects to Apple Health
/// when the user asks, runs sync at the right moments and publishes its
/// status for the UI. One coordinator serves every window; the app puts it
/// in the environment. The Mac has no Health store and no coordinator.
///
/// Sync runs, once connected:
/// - when the app becomes active (`sceneDidBecomeActive()`);
/// - about two seconds after a save on the main context that touches
///   `WeightEntry`, `FoodEntry` or `PendingHealthDeletion`;
/// - when HealthKit's background delivery reports new weight or Active
///   Energy data. The observer's completion handler runs only after the
///   sync that handles it has finished.
///
/// Permission is asked for only from `connect()`, never at launch.
@Observable
@MainActor
final class HealthSyncCoordinator {
    /// Launch argument that, together with `AppStore.uiTestingArgument`,
    /// swaps HealthKit for `FakeHealthGateway`, so UI tests never touch
    /// HealthKit or show the permission sheet.
    nonisolated static let fakeHealthArgument = "-fake-health"

    /// Launch argument that makes the fake's `connect()` wait this many
    /// seconds, so UI tests can see the connecting state. Only read with
    /// the fake.
    nonisolated static let fakeConnectDelayArgument = "-fake-health-connect-delay"

    /// Launch argument that, with `YES`, gives the fake a birth date, sex and
    /// height, so UI tests can fill the profile from it. Only read with the
    /// fake.
    nonisolated static let fakeProfileArgument = "-fake-health-profile"

    /// The source name of the weight the UI-test fake starts with.
    static let fakeScaleSourceName = "Smart Scale"

    /// What the user lets the app do with one kind of Health data.
    enum Category: String, CaseIterable, Identifiable, Sendable {
        /// Weight: read from Health and written to it.
        case weight
        /// Active Energy: read only.
        case activeEnergy
        /// Logged food, written as dietary data: write only.
        case nutrition

        var id: Self { self }
    }

    enum Status: Equatable, Sendable {
        /// Not connected yet, or the user hasn't been asked about this type.
        case notConnected
        /// Connected. HealthKit hides read permission, so for read-only
        /// Active Energy this only means the user was asked: denied reads
        /// look like no data ("No data from Health"), never "denied".
        case connected
        /// The user turned off writing this type to Health (for nutrition:
        /// every dietary type). Its writes are skipped until it's allowed.
        case notAllowed
    }

    // MARK: State for the UI

    /// Whether this device has a Health store.
    private(set) var isAvailable = false
    /// Whether the user connected Apple Health on this device. Stored in
    /// the device-local `HealthSyncState`, next to the query anchors.
    private(set) var isConnected = false
    /// Per-category status; every category is `.notConnected` until connected.
    private(set) var statuses: [Category: Status] = Dictionary(uniqueKeysWithValues: Category.allCases.map { ($0, Status.notConnected) })
    /// Whether a sync pass is running.
    private(set) var isSyncing = false
    /// When the last successful pass started.
    private(set) var lastSyncDate: Date? = nil
    /// Progress through the first pass (the history backfill); `nil` at
    /// other times.
    private(set) var firstSyncProgress: SyncProgress? = nil
    /// Why the last connect or pass failed; cleared by a successful pass.
    private(set) var lastError: (any Error)? = nil

    // MARK: Internals

    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let gateway: any HealthGateway
    /// Created off the main actor on first use; see `engine()`.
    @ObservationIgnored private var engineTask: Task<HealthSyncEngine, Never>?
    @ObservationIgnored private let saveDebounce: Duration
    /// Zero except in UI tests; see `fakeConnectDelayArgument`.
    @ObservationIgnored private let connectDelay: Duration
    /// Seeds the UI-test fake; awaited before anything uses the gateway.
    @ObservationIgnored private let preparation: Task<Void, Never>?
    @ObservationIgnored private var saveObserver: (any NSObjectProtocol)?
    @ObservationIgnored private var pendingSaveSync: Task<Void, Never>?
    @ObservationIgnored private var currentRun: Task<Void, Never>?
    @ObservationIgnored private var rerunRequested = false
    @ObservationIgnored private var observation: Task<Void, Never>?

    private static let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "HealthSync")

    /// The app's coordinator: HealthKit, or the seeded fake when launched
    /// with `-ui-testing YES -fake-health YES`.
    static func make(container: ModelContainer, arguments: [String] = ProcessInfo.processInfo.arguments) -> HealthSyncCoordinator {
        if usesFakeHealth(arguments: arguments) {
            let fake = FakeHealthGateway()
            let profile = arguments.contains(fakeProfileArgument) ? fakeProfile : BodyProfile()
            return HealthSyncCoordinator(
                container: container,
                gateway: fake,
                isAvailable: true,
                preparation: Task {
                    await fake.setProfile(profile)
                    _ = await fake.addExternalWeight(
                        kilograms: 72.5,
                        date: Date.now.addingTimeInterval(-3600),
                        sourceName: HealthSyncCoordinator.fakeScaleSourceName
                    )
                },
                connectDelay: fakeConnectDelay(arguments: arguments)
            )
        }
        let healthKit = HealthKitGateway()
        return HealthSyncCoordinator(container: container, gateway: healthKit, isAvailable: healthKit.isAvailable())
    }

    /// What `fakeProfileArgument` puts in the fake.
    private static var fakeProfile: BodyProfile {
        BodyProfile(
            birthDate: Calendar.current.date(from: DateComponents(year: 1990, month: 3, day: 2)),
            sex: .male,
            heightCentimetres: 180)
    }

    /// Whether to use the fake gateway. Only UI-test launches may: a normal
    /// launch always talks to HealthKit.
    nonisolated static func usesFakeHealth(arguments: [String]) -> Bool {
        arguments.contains(AppStore.uiTestingArgument) && arguments.contains(fakeHealthArgument)
    }

    /// The seconds after `fakeConnectDelayArgument`, or zero.
    private nonisolated static func fakeConnectDelay(arguments: [String]) -> Duration {
        guard let index = arguments.firstIndex(of: fakeConnectDelayArgument),
              let seconds = arguments.dropFirst(index + 1).first.flatMap({ Int($0) })
        else { return .zero }
        return .seconds(seconds)
    }

    /// - Parameters:
    ///   - isAvailable: the gateway's availability, known synchronously so
    ///     the UI doesn't briefly show Health as unavailable.
    ///   - preparation: work to finish before the gateway is first used.
    ///   - saveDebounce: how long after a relevant save to wait for more
    ///     saves before syncing.
    ///   - connectDelay: how long `connect()` waits before it starts.
    init(
        container: ModelContainer,
        gateway: any HealthGateway,
        isAvailable: Bool,
        preparation: Task<Void, Never>? = nil,
        saveDebounce: Duration = .seconds(2),
        connectDelay: Duration = .zero
    ) {
        self.container = container
        self.gateway = gateway
        self.isAvailable = isAvailable
        self.preparation = preparation
        self.saveDebounce = saveDebounce
        self.connectDelay = connectDelay

        let state = try? ModelContext(container).fetch(FetchDescriptor<HealthSyncState>()).first
        self.isConnected = isAvailable && (state?.isConnected ?? false)
        self.lastSyncDate = state?.lastSyncDate

        // Only the main context: the engine saves in its own context, so
        // its writes don't trigger another pass.
        saveObserver = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: container.mainContext,
            queue: .main
        ) { [weak self] notification in
            guard HealthSyncCoordinator.touchesSyncedModels(notification.userInfo) else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                self.scheduleSyncAfterSave()
            }
        }
    }

    // MARK: Launch

    /// Call once at launch, from the app's `init`. If the user connected
    /// before, turns background delivery on and starts the observer queries
    /// (HealthKit needs them set up early at launch to deliver updates in
    /// the background) and refreshes the per-type status. Never asks for
    /// permission.
    func start() {
        Task {
            if isConnected {
                await startBackgroundUpdates()
            }
            await refreshStatuses()
        }
    }

    // MARK: Actions

    /// Asks for Health permission (the system sheet, for types not yet
    /// asked about), records the connection, starts background updates and
    /// runs the first sync.
    func connect() async {
        await preparation?.value
        guard isAvailable else {
            lastError = HealthGatewayError.unavailable
            return
        }
        if connectDelay > .zero {
            try? await Task.sleep(for: connectDelay)
        }
        do {
            try await gateway.requestAuthorization(toShare: HealthDataType.shareTypes, read: HealthDataType.readTypes)
            try saveConnected(true)
        } catch {
            lastError = error
            await refreshStatuses()
            return
        }
        isConnected = true
        lastError = nil
        await startBackgroundUpdates()
        await refreshStatuses()
        await syncNow()
    }

    /// Reads the date of birth, biological sex and height from Apple Health
    /// for Settings' Fill from Health. Connections made before the profile
    /// types existed haven't been asked for them, so this asks first (the
    /// system sheet shows only for types not yet asked about), read-only.
    /// Nothing is written to Health. Returns nil when Health isn't connected
    /// or the permission request fails.
    func readProfile() async -> BodyProfile? {
        await preparation?.value
        guard isAvailable, isConnected else { return nil }
        do {
            try await gateway.requestAuthorization(toShare: [], read: HealthDataType.profileTypes)
        } catch {
            lastError = error
            return nil
        }
        return await gateway.readProfile()
    }

    /// Turns sync off on this device, as if Apple Health had never been
    /// connected: no pass starts after this returns, and Settings > Apple
    /// Health offers Connect Apple Health again. Waits for a running pass
    /// to finish, then saves the device-local flag.
    ///
    /// Nothing is deleted, here or in Health. Query anchors, written
    /// versions and queued tombstones stay for the next `connect()`.
    /// HealthKit permission stays too (apps can't revoke it), and so does
    /// background delivery until the next launch; its updates do nothing
    /// while disconnected.
    ///
    /// Throws if the flag can't be saved. Sync stays off in memory either
    /// way, but the next launch would reconnect.
    func disconnect() async throws {
        isConnected = false
        pendingSaveSync?.cancel()
        pendingSaveSync = nil
        await currentRun?.value
        try saveConnected(false)
        await refreshStatuses()
    }

    /// Runs a sync pass now, and returns when it has finished. If a pass is
    /// already running, another runs after it (it may have read the store
    /// before the change that prompted this call), and this returns when
    /// that one finishes. Does nothing until connected.
    func syncNow() async {
        guard isConnected else { return }
        if let running = currentRun {
            rerunRequested = true
            await running.value
            return
        }
        let run = Task { await runPasses() }
        currentRun = run
        await run.value
    }

    /// The app came to the foreground.
    func sceneDidBecomeActive() {
        guard isConnected else { return }
        Task { await syncNow() }
    }

    // MARK: Triggers

    /// Whether a `ModelContext.didSave` notification inserted, updated or
    /// deleted any model that sync writes to Health.
    nonisolated static func touchesSyncedModels(_ userInfo: [AnyHashable: Any]?) -> Bool {
        guard let userInfo else { return false }
        let keys: [ModelContext.NotificationKey] = [.insertedIdentifiers, .updatedIdentifiers, .deletedIdentifiers]
        return keys.contains { key in
            let identifiers = userInfo[key.rawValue] as? [PersistentIdentifier] ?? []
            return identifiers.contains { syncedEntityNames.contains($0.entityName) }
        }
    }

    private nonisolated static let syncedEntityNames: Set<String> = [
        Schema.entityName(for: WeightEntry.self),
        Schema.entityName(for: FoodEntry.self),
        Schema.entityName(for: PendingHealthDeletion.self),
    ]

    /// Syncs once saves have been quiet for `saveDebounce`.
    private func scheduleSyncAfterSave() {
        guard isConnected else { return }
        pendingSaveSync?.cancel()
        pendingSaveSync = Task {
            do {
                try await Task.sleep(for: saveDebounce)
            } catch {
                return  // Cancelled by a later save.
            }
            await syncNow()
        }
    }

    /// Turns background delivery on and handles observer updates until the
    /// app quits. Each update gets its own sync request, so updates that
    /// arrive together share passes; its completion handler runs after the
    /// pass that covers it.
    private func startBackgroundUpdates() async {
        guard observation == nil else { return }
        await preparation?.value
        do {
            try await gateway.enableBackgroundDelivery()
        } catch {
            // Foreground and save triggers still work without it.
            Self.logger.error("Could not enable Health background delivery: \(error.localizedDescription, privacy: .public)")
        }
        // Register the observer queries before returning, so updates sent
        // right after `connect()` aren't missed.
        let updates = await gateway.observeChanges()
        observation = Task {
            for await update in updates {
                Task {
                    await syncNow()
                    update.complete()
                }
            }
        }
    }

    // MARK: Passes

    private func runPasses() async {
        await preparation?.value
        isSyncing = true
        // A rerun requested before `disconnect()` doesn't run.
        repeat {
            rerunRequested = false
            await runPass()
        } while rerunRequested && isConnected
        isSyncing = false
        currentRun = nil
        await refreshStatuses()
    }

    private func runPass() async {
        let isFirstSync = lastSyncDate == nil
        let (updates, continuation) = AsyncStream.makeStream(of: SyncProgress.self, bufferingPolicy: .bufferingNewest(1))
        var reporter: Task<Void, Never>?
        var report: (@Sendable (SyncProgress) -> Void)?
        if isFirstSync {
            reporter = Task {
                for await update in updates {
                    firstSyncProgress = update
                }
            }
            report = { update in _ = continuation.yield(update) }
        }

        let result = await engine().run(progress: report)
        continuation.finish()
        await reporter?.value
        firstSyncProgress = nil

        for error in result.failedHealthDeletions {
            // Kept for the next pass; the rest of the pass still ran.
            Self.logger.error("A Health deletion failed: \(error.localizedDescription, privacy: .public)")
        }
        if let error = result.error {
            lastError = error
            Self.logger.error("Health sync failed: \(error.localizedDescription, privacy: .public)")
        } else {
            lastSyncDate = result.startedAt
            lastError = nil
        }
    }

    /// The sync engine, created on first use in a detached task. The
    /// engine's model context is created in its initialiser, and SwiftData
    /// ties a context created on the main thread to the main queue, so
    /// creating it here on the main actor would run every pass's store work
    /// on the main thread.
    private func engine() async -> HealthSyncEngine {
        if let engineTask {
            return await engineTask.value
        }
        let container = container
        let gateway = gateway
        let task = Task.detached {
            HealthSyncEngine(modelContainer: container, gateway: gateway)
        }
        engineTask = task
        return await task.value
    }

    // MARK: Status

    private func refreshStatuses() async {
        guard isConnected else {
            statuses = Dictionary(uniqueKeysWithValues: Category.allCases.map { ($0, Status.notConnected) })
            return
        }
        let weight = Self.status(await gateway.authorizationStatus(for: .bodyMass))
        var dietary: [HealthWriteAuthorization] = []
        for type in HealthDataType.dietaryTypes {
            dietary.append(await gateway.authorizationStatus(for: type))
        }
        let nutrition: Status = if dietary.contains(.authorized) {
            .connected
        } else if dietary.allSatisfy({ $0 == .notDetermined }) {
            .notConnected
        } else {
            .notAllowed
        }
        statuses = [.weight: weight, .activeEnergy: .connected, .nutrition: nutrition]
    }

    private static func status(_ authorization: HealthWriteAuthorization) -> Status {
        switch authorization {
        case .authorized: .connected
        case .denied: .notAllowed
        case .notDetermined: .notConnected
        }
    }

    /// Saves the connection in a context of its own, so it never joins the
    /// main context's undo stack.
    private func saveConnected(_ connected: Bool) throws {
        let context = ModelContext(container)
        let state = try HealthSyncState.current(in: context)
        state.isConnected = connected
        try context.save()
    }
}
#endif
