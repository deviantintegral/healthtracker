import Foundation
import HealthCore
import Observation
import Synchronization
import WatchConnectivity

/// The watch's end of the link to the iPhone. It keeps the last snapshot
/// (also on disk, so the app opens with it) and sends log requests. The
/// watch has no store: every log is written by the iPhone.
@Observable
@MainActor
final class WatchSession {
    /// Where a food row or the weight's Log button stands.
    enum LogState: Equatable {
        case sending
        /// The iPhone logged it.
        case logged
        /// Queued with `transferUserInfo`: the iPhone logs it when it can.
        case queued
        case failed(String)
    }

    /// The `states` key of the weight's Log button. Food rows use the
    /// food's ID.
    static let weightKey = "weight"
    /// The `states` key of an edit to the latest weight, apart from the
    /// Log button's so neither overwrites the other.
    static let weightEditKey = "weightEdit"

    private(set) var snapshot: WatchSnapshot?
    private(set) var states: [String: LogState] = [:]
    /// The food logged last, whose state the Log page shows.
    private(set) var lastLoggedFood: WatchSnapshot.Food?
    /// The weight edited last, whose state (`weightEditKey`) the Weight
    /// page shows while it's still the latest weight.
    private(set) var editedWeightID: String?
    /// The latest queued request for each `states` key, until the
    /// snapshot's outcomes say what became of it.
    @ObservationIgnored private var queuedRequests: [String: UUID] = [:]
    /// Requests made before the session finished activating, sent once it
    /// has.
    @ObservationIgnored private var unsentRequests: [(request: WatchLogRequest, key: String)] = []

    @ObservationIgnored private var delegate: Delegate?
    @ObservationIgnored private let cacheURL = URL.applicationSupportDirectory.appending(path: "WatchSnapshot.json")

    init() {
        snapshot = (try? Data(contentsOf: cacheURL)).flatMap { try? WatchSnapshot.decode($0) }
    }

    func start() {
        guard WCSession.isSupported(), delegate == nil else { return }
        let delegate = Delegate(
            didActivate: { [weak self] context in
                Task { @MainActor in
                    if let context { self?.receive(snapshotData: context) }
                    self?.sendUnsentRequests()
                    self?.requestSnapshot()
                }
            },
            didReceiveSnapshot: { [weak self] data in
                Task { @MainActor in self?.receive(snapshotData: data) }
            },
            transferDidFail: { [weak self] requestData in
                Task { @MainActor in self?.transferFailed(requestData) }
            }
        )
        self.delegate = delegate
        WCSession.default.delegate = delegate
        WCSession.default.activate()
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
        lastLoggedFood = food
        send(WatchLogRequest(tappedAt: .now, payload: .food(id: food.id, amount: food.amount)), key: food.id)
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
        for (key, id) in queuedRequests {
            guard let outcome = received.requestOutcomes.first(where: { $0.requestID == id }) else { continue }
            states[key] = outcome.failure.map { .failed($0.message) } ?? .logged
            queuedRequests[key] = nil
        }
        try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: cacheURL, options: .atomic)
    }

    /// Sends with `sendMessage` when the iPhone is reachable (it wakes the
    /// iPhone app and replies), and otherwise queues with
    /// `transferUserInfo`. A failed message is queued too; the iPhone
    /// ignores a request ID it already applied, so it can't log twice.
    private func send(_ request: WatchLogRequest, key: String) {
        guard let data = try? request.encoded() else {
            states[key] = .failed(WatchLogFailure.notSaved.message)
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
        guard session.isReachable else {
            queue(message, id: request.id, key: key)
            return
        }
        states[key] = .sending
        let id = request.id
        // WatchConnectivity calls both handlers on its own queue. `@Sendable`
        // keeps them from inheriting the main actor, which would trap.
        session.sendMessage(message, replyHandler: { @Sendable [weak self] reply in
            let replyData = reply[WatchMessageKey.reply] as? Data
            let snapshotData = reply[WatchMessageKey.snapshot] as? Data
            Task { @MainActor in self?.handleReply(replyData, snapshot: snapshotData, key: key) }
        }, errorHandler: { @Sendable [weak self] _ in
            Task { @MainActor in self?.queue([WatchMessageKey.request: data], id: id, key: key) }
        })
    }

    private func sendUnsentRequests() {
        let unsent = unsentRequests
        unsentRequests = []
        for (request, key) in unsent {
            send(request, key: key)
        }
    }

    private func queue(_ message: [String: Any], id: UUID, key: String) {
        WCSession.default.transferUserInfo(message)
        states[key] = .queued
        queuedRequests[key] = id
    }

    /// A queued request WatchConnectivity couldn't deliver.
    private func transferFailed(_ requestData: Data) {
        guard let request = try? WatchLogRequest.decode(requestData),
              let key = queuedRequests.first(where: { $0.value == request.id })?.key
        else { return }
        queuedRequests[key] = nil
        states[key] = .failed(WatchLogFailure.notSaved.message)
    }

    private func handleReply(_ data: Data?, snapshot: Data?, key: String) {
        if let snapshot { receive(snapshotData: snapshot) }
        guard let data, let reply = try? WatchLogReply.decode(data) else {
            states[key] = .failed(WatchLogFailure.notSaved.message)
            return
        }
        states[key] = reply.failure.map { .failed($0.message) } ?? .logged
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
