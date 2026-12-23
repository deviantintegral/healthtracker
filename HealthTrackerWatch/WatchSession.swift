import Foundation
import HealthCore
import Observation
import Synchronization
import WatchConnectivity
import WidgetKit

/// The watch's end of the link to the iPhone. It keeps the last snapshot
/// (also in the App Group file, so the app opens with it and the
/// complications can read it) and sends log requests. The watch has no
/// store: every log, and every undo of one, is a request the iPhone applies.
@Observable
@MainActor
final class WatchSession {
    /// Where a food row, quick calories or the weight's Log button stands.
    enum LogState: Equatable {
        case sending
        /// The iPhone logged it.
        case logged
        /// Queued with `transferUserInfo`: the iPhone logs it when it can.
        case queued
        case failed(String)
    }

    /// The `states` key of the weight's Log button. Food rows use the
    /// food's ID, and quick calories `quickCaloriesKey`.
    static let weightKey = "weight"
    /// The `states` key of an edit to the latest weight, apart from the
    /// Log button's so neither overwrites the other.
    static let weightEditKey = "weightEdit"
    /// The `states` key of a quick calories log (and its undo).
    static let quickCaloriesKey = "quickCalories"

    /// What the Log page logged last: a food, or quick calories.
    struct LoggedItem: Equatable {
        /// Its `states` key: the food's ID, or `quickCaloriesKey`.
        let key: String
        let name: String
        /// A second line: for quick calories, the energy logged.
        let detail: String?
    }

    private(set) var snapshot: WatchSnapshot?
    private(set) var states: [String: LogState] = [:]
    /// The food or quick calories logged last, whose state the Log page
    /// shows (the undo's state once `lastFoodUndoID` is set).
    private(set) var lastLogged: LoggedItem?

    /// The request that logged `lastLogged`, which an undo names.
    struct FoodRequest: Equatable {
        let id: UUID
        let tappedAt: Date
    }

    /// A request queued with `transferUserInfo`, and whether it's an undo
    /// (its failure is worded differently).
    private struct QueuedRequest {
        let id: UUID
        let isUndo: Bool
    }

    private(set) var lastFoodRequest: FoodRequest?
    /// The undo request sent for `lastLogged`. Non-nil means it was
    /// undone (or is being undone): `states` then holds the undo's state
    /// under its key.
    private(set) var lastFoodUndoID: UUID?
    /// The weight edited last, whose state (`weightEditKey`) the Weight
    /// page shows while it's still the latest weight.
    private(set) var editedWeightID: String?
    /// The latest queued request for each `states` key, until the
    /// snapshot's outcomes say what became of it.
    @ObservationIgnored private var queuedRequests: [String: QueuedRequest] = [:]
    /// The latest request sent for each `states` key. A log and its undo
    /// share a key, and the same food can be logged again, so a late answer
    /// for an older request mustn't overwrite the newer one's state.
    @ObservationIgnored private var latestRequests: [String: UUID] = [:]
    /// Requests made before the session finished activating, sent once it
    /// has.
    @ObservationIgnored private var unsentRequests: [(request: WatchLogRequest, key: String)] = []

    @ObservationIgnored private var delegate: Delegate?
    /// Whether the session has activated and how many snapshots
    /// WatchConnectivity has handed over that `receive` hasn't saved yet,
    /// so the background task doesn't end before they're saved.
    @ObservationIgnored private let deliveries = Deliveries()
    /// Where the last snapshot is kept: the App Group file the
    /// complications read, or Application Support when there's no group
    /// (then there are no complications either).
    @ObservationIgnored private let cacheURL = WatchSnapshotFile.url
        ?? URL.applicationSupportDirectory.appending(path: WatchSnapshotFile.fileName)
    /// The figures of the saved snapshot, so the complications' timelines
    /// are reloaded only when they change.
    @ObservationIgnored private var complicationFigures: WatchComplication.Figures?

    init() {
        snapshot = (try? Data(contentsOf: cacheURL)).flatMap { try? WatchSnapshot.decode($0) }
        complicationFigures = snapshot.map(WatchComplication.Figures.init)
    }

    /// Activates the session. Called at launch (also a background launch
    /// for a complication update); later calls do nothing.
    func start() {
        guard WCSession.isSupported(), delegate == nil else { return }
        let deliveries = deliveries
        let delegate = Delegate(
            didActivate: { [weak self] context in
                if context != nil { deliveries.begin() }
                deliveries.markActivated()
                Task { @MainActor in
                    if let context {
                        self?.receive(snapshotData: context)
                        deliveries.end()
                    }
                    self?.sendUnsentRequests()
                    self?.requestSnapshot()
                }
            },
            didReceiveSnapshot: { [weak self] data in
                deliveries.begin()
                Task { @MainActor in
                    self?.receive(snapshotData: data)
                    deliveries.end()
                }
            },
            transferDidFail: { [weak self] requestData in
                Task { @MainActor in self?.transferFailed(requestData) }
            }
        )
        self.delegate = delegate
        WCSession.default.delegate = delegate
        WCSession.default.activate()
    }

    /// The `.watchConnectivity` background task: starts the session and
    /// returns once WatchConnectivity has delivered what it has pending
    /// and `receive` has saved it, or after about 10 seconds. watchOS gives
    /// a background task little time, and returning ends it, so the wait
    /// is bounded: anything still pending is delivered at the next launch.
    /// Polling is used because WatchConnectivity has no "delivered
    /// everything" callback.
    func receivePendingContent() async {
        start()
        guard WCSession.isSupported() else { return }
        let deadline = ContinuousClock.now + .seconds(10)
        // Done only when two polls in a row agree, in case
        // `hasContentPending` clears just before the delegate's callback
        // counts the delivery.
        var settledPolls = 0
        while ContinuousClock.now < deadline {
            // `hasContentPending` is only meaningful once activated. The
            // delegate's own flag, set after it has counted the
            // activation's application context, avoids reading
            // `activationState` before that context is counted.
            if deliveries.isActivated, !WCSession.default.hasContentPending, !deliveries.inFlight {
                settledPolls += 1
                if settledPolls == 2 { return }
            } else {
                settledPolls = 0
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Asks the iPhone for a fresh snapshot, if it's reachable now.
    func requestSnapshot() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        // The iPhone replies with the snapshot and also updates the
        // application context.
        session.sendMessage([WatchMessageKey.snapshotRequest: true], replyHandler: { @Sendable [weak self] reply in
            guard let data = reply[WatchMessageKey.snapshot] as? Data else { return }
            Task { @MainActor in self?.receive(snapshotData: data) }
        }, errorHandler: nil)
    }

    func log(_ food: WatchSnapshot.Food) {
        let request = WatchLogRequest(tappedAt: .now, payload: .food(id: food.id, amount: food.amount))
        lastLogged = LoggedItem(key: food.id, name: food.name, detail: nil)
        lastFoodRequest = FoodRequest(id: request.id, tappedAt: request.tappedAt)
        lastFoodUndoID = nil
        send(request, key: food.id)
    }

    /// Asks the iPhone to log quick calories into the current meal.
    /// `energyText` is the energy entered ("855 kcal"), which the Log page
    /// shows under the name.
    func logQuickCalories(_ value: QuickCalories, energyText: String) {
        let request = WatchLogRequest(tappedAt: .now, payload: .quickCalories(value))
        lastLogged = LoggedItem(key: Self.quickCaloriesKey, name: value.displayName, detail: energyText)
        lastFoodRequest = FoodRequest(id: request.id, tappedAt: request.tappedAt)
        lastFoodUndoID = nil
        send(request, key: Self.quickCaloriesKey)
    }

    /// Asks the iPhone to delete the entries the last log (a food or quick
    /// calories) made. Only a request: the watch deletes nothing itself.
    func undoLastFood() {
        guard let food = lastLogged, let logged = lastFoodRequest, lastFoodUndoID == nil,
              let state = states[food.key], state == .logged || state == .queued
        else { return }
        let request = WatchLogRequest(tappedAt: .now, payload: .undoFood(requestID: logged.id))
        lastFoodUndoID = request.id
        // A log still queued reaches the iPhone later, and an undo sent by
        // message would arrive first and find nothing to undo. `transferUserInfo`
        // delivers in order, so queue the undo behind it.
        send(request, key: food.key, alwaysQueue: state == .queued)
    }

    func logWeight(kilograms: Double) {
        // A new weight replaces the one an earlier edit's outcome was about.
        if states[Self.weightEditKey] != .sending {
            states[Self.weightEditKey] = nil
            editedWeightID = nil
        }
        send(WatchLogRequest(tappedAt: .now, payload: .weight(kilograms: kilograms)), key: Self.weightKey)
    }

    /// Asks the iPhone to change the value of a weight entered in
    /// HealthTracker. Only the value changes; the iPhone keeps its time.
    func editWeight(_ weight: WatchSnapshot.LatestWeight, kilograms: Double) {
        editedWeightID = weight.id
        send(WatchLogRequest(tappedAt: .now, payload: .updateWeight(id: weight.id, kilograms: kilograms)), key: Self.weightEditKey)
    }

    /// Searches the user's foods and recipes on the iPhone. `nil` when the
    /// iPhone isn't reachable or doesn't answer within
    /// `WatchFoodSearch.replyTimeout`, so the picker filters its own list.
    func search(_ text: String) async -> [WatchSnapshot.Food]? {
        let session = WCSession.default
        let request = WatchSearchRequest(text: text)
        guard session.activationState == .activated, session.isReachable, let data = try? request.encoded() else { return nil }
        let id = request.id
        return await withCheckedContinuation { continuation in
            let wait = SearchWait(continuation)
            // `@Sendable`: WatchConnectivity calls these on its own queue.
            session.sendMessage([WatchMessageKey.searchRequest: data], replyHandler: { @Sendable reply in
                let decoded = (reply[WatchMessageKey.searchReply] as? Data).flatMap { try? WatchSearchReply.decode($0) }
                // A reply for another request isn't this search's answer.
                wait.finish(decoded?.requestID == id ? decoded?.foods : nil)
            }, errorHandler: { @Sendable _ in
                wait.finish(nil)
            })
            Task {
                try? await Task.sleep(for: WatchFoodSearch.replyTimeout)
                wait.finish(nil)
            }
        }
    }

    // MARK: Internals

    private func receive(snapshotData data: Data) {
        guard let received = try? WatchSnapshot.decode(data) else { return }
        // Application context and replies can arrive out of order.
        if let snapshot, snapshot.createdAt > received.createdAt { return }
        snapshot = received
        for (key, queued) in queuedRequests {
            guard let outcome = received.requestOutcomes.first(where: { $0.requestID == queued.id }) else { continue }
            states[key] = outcome.failure.map { .failed($0.message(forUndo: queued.isUndo)) } ?? .logged
            queuedRequests[key] = nil
        }
        try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? data.write(to: cacheURL, options: .atomic)) != nil else { return }
        // Only when what the complications draw changed: background
        // reloads count against WidgetKit's budget, and a snapshot comes
        // after every change on the iPhone.
        let figures = WatchComplication.Figures(received)
        if figures != complicationFigures {
            complicationFigures = figures
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Sends with `sendMessage` when the iPhone is reachable (it wakes the
    /// iPhone app and replies), and otherwise queues with
    /// `transferUserInfo`. A failed message is queued too; the iPhone
    /// ignores a request ID it already applied, so it can't log twice.
    /// `alwaysQueue` skips `sendMessage`, for an undo of a log that is itself
    /// still queued.
    private func send(_ request: WatchLogRequest, key: String, alwaysQueue: Bool = false) {
        let isUndo = request.payload.isUndo
        latestRequests[key] = request.id
        guard let data = try? request.encoded() else {
            states[key] = .failed(WatchLogFailure.notSaved.message(forUndo: isUndo))
            return
        }
        let session = WCSession.default
        queuedRequests[key] = nil
        guard session.activationState == .activated else {
            // Just launched: sent from `didActivate`.
            unsentRequests.append((request, key))
            states[key] = .sending
            return
        }
        let message: [String: Any] = [WatchMessageKey.request: data]
        guard session.isReachable, !alwaysQueue else {
            queue(message, request: request, key: key)
            return
        }
        states[key] = .sending
        let id = request.id
        // WatchConnectivity calls both handlers on its own queue. `@Sendable`
        // keeps them from inheriting the main actor, which would trap.
        session.sendMessage(message, replyHandler: { @Sendable [weak self] reply in
            let replyData = reply[WatchMessageKey.reply] as? Data
            let snapshotData = reply[WatchMessageKey.snapshot] as? Data
            Task { @MainActor in
                self?.handleReply(replyData, snapshot: snapshotData, key: key, id: id, isUndo: isUndo)
            }
        }, errorHandler: { @Sendable [weak self] _ in
            Task { @MainActor in self?.queue([WatchMessageKey.request: data], request: request, key: key) }
        })
    }

    private func sendUnsentRequests() {
        let unsent = unsentRequests
        unsentRequests = []
        for (request, key) in unsent {
            send(request, key: key)
        }
    }

    /// Queues the request. It is always sent, but it only becomes the
    /// key's state while it's still the key's latest request.
    private func queue(_ message: [String: Any], request: WatchLogRequest, key: String) {
        WCSession.default.transferUserInfo(message)
        guard latestRequests[key] == request.id else { return }
        states[key] = .queued
        queuedRequests[key] = QueuedRequest(id: request.id, isUndo: request.payload.isUndo)
    }

    /// A queued request WatchConnectivity couldn't deliver.
    private func transferFailed(_ requestData: Data) {
        guard let request = try? WatchLogRequest.decode(requestData) else { return }
        if request.id == lastFoodRequest?.id, lastFoodUndoID != nil, let food = lastLogged {
            // The log never left the watch, so there's nothing to undo:
            // say the log failed, whatever becomes of the queued undo.
            lastFoodUndoID = nil
            queuedRequests[food.key] = nil
            latestRequests[food.key] = request.id
            states[food.key] = .failed(WatchLogFailure.notSaved.message)
            return
        }
        guard let key = queuedRequests.first(where: { $0.value.id == request.id })?.key else { return }
        queuedRequests[key] = nil
        states[key] = .failed(WatchLogFailure.notSaved.message(forUndo: request.payload.isUndo))
    }

    private func handleReply(_ data: Data?, snapshot: Data?, key: String, id: UUID, isUndo: Bool) {
        if let snapshot { receive(snapshotData: snapshot) }
        guard latestRequests[key] == id else { return }
        guard let data, let reply = try? WatchLogReply.decode(data) else {
            states[key] = .failed(WatchLogFailure.notSaved.message(forUndo: isUndo))
            return
        }
        states[key] = reply.failure.map { .failed($0.message(forUndo: isUndo)) } ?? .logged
    }

    /// Resumes a search once: with the reply, or `nil` on an error or the
    /// timeout, whichever comes first.
    private final class SearchWait: Sendable {
        private let continuation: Mutex<CheckedContinuation<[WatchSnapshot.Food]?, Never>?>

        init(_ continuation: CheckedContinuation<[WatchSnapshot.Food]?, Never>) {
            self.continuation = Mutex(continuation)
        }

        func finish(_ foods: [WatchSnapshot.Food]?) {
            let pending = continuation.withLock { pending in
                defer { pending = nil }
                return pending
            }
            pending?.resume(returning: foods)
        }
    }

    /// Whether the session has activated, and how many snapshots have been
    /// handed from WatchConnectivity's queue to the main actor and not yet
    /// saved.
    private final class Deliveries: Sendable {
        private let state = Mutex((activated: false, count: 0))

        var isActivated: Bool { state.withLock { $0.activated } }
        var inFlight: Bool { state.withLock { $0.count > 0 } }

        func markActivated() { state.withLock { $0.activated = true } }
        func begin() { state.withLock { $0.count += 1 } }
        func end() { state.withLock { $0.count -= 1 } }
    }

    /// WatchConnectivity calls this on its own queue. It passes on only
    /// `Data`, so nothing that isn't `Sendable` crosses to the main actor.
    private final class Delegate: NSObject, WCSessionDelegate, Sendable {
        let didActivate: @Sendable (Data?) -> Void
        let didReceiveSnapshot: @Sendable (Data) -> Void
        let transferDidFail: @Sendable (Data) -> Void

        init(
            didActivate: @escaping @Sendable (Data?) -> Void,
            didReceiveSnapshot: @escaping @Sendable (Data) -> Void,
            transferDidFail: @escaping @Sendable (Data) -> Void
        ) {
            self.didActivate = didActivate
            self.didReceiveSnapshot = didReceiveSnapshot
            self.transferDidFail = transferDidFail
        }

        func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
            didActivate(session.receivedApplicationContext[WatchMessageKey.snapshot] as? Data)
        }

        func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
            if let data = applicationContext[WatchMessageKey.snapshot] as? Data {
                didReceiveSnapshot(data)
            }
        }

        /// Complication updates from the iPhone (`transferCurrentComplicationUserInfo`)
        /// carry a snapshot, handled like the application context. The
        /// watch's own `transferUserInfo` requests go the other way.
        func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
            if let data = userInfo[WatchMessageKey.snapshot] as? Data {
                didReceiveSnapshot(data)
            }
        }

        func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: (any Error)?) {
            guard error != nil, let data = userInfoTransfer.userInfo[WatchMessageKey.request] as? Data else { return }
            transferDidFail(data)
        }

        func sessionReachabilityDidChange(_ session: WCSession) {
            // Picks up changes made while the iPhone was out of reach.
            if session.isReachable {
                didActivate(nil)
            }
        }
    }
}
