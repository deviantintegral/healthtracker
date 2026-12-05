import Foundation
import HealthCore
import Observation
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

    private(set) var snapshot: WatchSnapshot?
    private(set) var states: [String: LogState] = [:]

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
                    self?.requestSnapshot()
                }
            },
            didReceiveSnapshot: { [weak self] data in
                Task { @MainActor in self?.receive(snapshotData: data) }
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
        session.sendMessage([WatchMessageKey.snapshotRequest: true], replyHandler: nil, errorHandler: nil)
    }

    func log(_ food: WatchSnapshot.Food) {
        send(WatchLogRequest(tappedAt: .now, payload: .food(id: food.id, amount: food.amount)), key: food.id)
    }

    func logWeight(kilograms: Double) {
        send(WatchLogRequest(tappedAt: .now, payload: .weight(kilograms: kilograms)), key: Self.weightKey)
    }

    // MARK: Internals

    private func receive(snapshotData data: Data) {
        guard let received = try? WatchSnapshot.decode(data) else { return }
        // Application context and replies can arrive out of order.
        if let snapshot, snapshot.createdAt > received.createdAt { return }
        snapshot = received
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
        let message: [String: Any] = [WatchMessageKey.request: data]
        guard session.activationState == .activated, session.isReachable else {
            queue(message, key: key)
            return
        }
        states[key] = .sending
        session.sendMessage(message, replyHandler: { [weak self] reply in
            let replyData = reply[WatchMessageKey.reply] as? Data
            let snapshotData = reply[WatchMessageKey.snapshot] as? Data
            Task { @MainActor in self?.handleReply(replyData, snapshot: snapshotData, key: key) }
        }, errorHandler: { [weak self] _ in
            Task { @MainActor in self?.queue(message, key: key) }
        })
    }

    private func queue(_ message: [String: Any], key: String) {
        WCSession.default.transferUserInfo(message)
        states[key] = .queued
    }

    private func handleReply(_ data: Data?, snapshot: Data?, key: String) {
        if let snapshot { receive(snapshotData: snapshot) }
        guard let data, let reply = try? WatchLogReply.decode(data) else {
            states[key] = .failed(WatchLogFailure.notSaved.message)
            return
        }
        states[key] = reply.failure.map { .failed($0.message) } ?? .logged
    }

    /// WatchConnectivity calls this on its own queue. It passes on only
    /// `Data`, so nothing that isn't `Sendable` crosses to the main actor.
    private final class Delegate: NSObject, WCSessionDelegate, Sendable {
        let didActivate: @Sendable (Data?) -> Void
        let didReceiveSnapshot: @Sendable (Data) -> Void

        init(didActivate: @escaping @Sendable (Data?) -> Void, didReceiveSnapshot: @escaping @Sendable (Data) -> Void) {
            self.didActivate = didActivate
            self.didReceiveSnapshot = didReceiveSnapshot
        }

        func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
            didActivate(session.receivedApplicationContext[WatchMessageKey.snapshot] as? Data)
        }

        func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
            if let data = applicationContext[WatchMessageKey.snapshot] as? Data {
                didReceiveSnapshot(data)
            }
        }

        func sessionReachabilityDidChange(_ session: WCSession) {
            // Picks up changes made while the iPhone was out of reach.
            if session.isReachable {
                didActivate(nil)
            }
        }
    }
}
