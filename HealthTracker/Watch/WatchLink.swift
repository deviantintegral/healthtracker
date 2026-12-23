#if os(iOS)
import Foundation
import HealthCore
import HealthIntents
import HealthStore
import os
import SwiftData
import WatchConnectivity

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "Watch")

/// The iPhone's end of the link to the Apple Watch app. The watch has no
/// store, so this keeps its snapshot current, logs what it asks for (and
/// takes back a log it asks to undo) and answers its food picker's searches.
///
/// A snapshot goes out (as the application context, which keeps only the
/// latest) at launch, when the app becomes active, shortly after any save
/// through the app's model contexts, when a display unit changes, and when
/// the watch asks. Requests are logged on the main context with HealthStore's
/// helpers, so Health sync, Spotlight and backups see them like any other
/// entry. iPhone only: the iPad has no paired watch and the Mac no
/// WatchConnectivity.
@MainActor
final class WatchLink {
    /// The IDs of requests already applied, the latest outcomes and the
    /// entries each food or quick calories request logged, for an undo
    /// (`WatchRequestLedger`, as JSON).
    /// Device state, not data: never synced or backed up.
    static let ledgerKey = "watchAppliedRequests"

    private let container: ModelContainer
    private let session: WCSession
    private var delegate: Delegate?
    private var observers: [any NSObjectProtocol] = []
    private var pendingSend: Task<Void, Never>?
    private var sentUnits: SiriAnswers.Units?
    /// The figures of the last complication push (in memory: a launch costs
    /// at most one extra push). Recorded when the transfer is queued; if it
    /// later fails, the application context still carries the snapshot and
    /// the next change of figures pushes again.
    private var lastPushedFigures: WatchComplication.Figures?

    /// `nil` where WatchConnectivity isn't supported (iPad).
    static func make(container: ModelContainer) -> WatchLink? {
        guard WCSession.isSupported() else { return nil }
        return WatchLink(container: container, session: .default)
    }

    private init(container: ModelContainer, session: WCSession) {
        self.container = container
        self.session = session
    }

    func start() {
        let delegate = Delegate(
            stateDidChange: { [weak self] in
                Task { @MainActor in self?.sendSnapshot() }
            },
            didReceiveRequest: { [weak self] data, reply in
                Task { @MainActor in
                    guard let self else { return }
                    let replyData = self.apply(requestData: data)
                    var message: [String: Any] = [:]
                    if let replyData { message[WatchMessageKey.reply] = replyData }
                    // The fresh snapshot rides along, so the watch's totals
                    // update with the check mark.
                    if let snapshot = self.snapshotData() { message[WatchMessageKey.snapshot] = snapshot }
                    reply?.send(message)
                    self.sendSnapshot()
                }
            },
            didReceiveSearch: { [weak self] data, reply in
                Task { @MainActor in
                    var message: [String: Any] = [:]
                    if let replyData = self?.search(requestData: data) { message[WatchMessageKey.searchReply] = replyData }
                    reply.send(message)
                }
            },
            didRequestSnapshot: { [weak self] reply in
                Task { @MainActor in
                    // The snapshot goes back in the reply too, so the watch
                    // gets it even while the application context can't be
                    // updated (the Simulator reports the watch app as not
                    // installed, for example).
                    var message: [String: Any] = [:]
                    if reply != nil, let snapshot = self?.snapshotData() { message[WatchMessageKey.snapshot] = snapshot }
                    reply?.send(message)
                    self?.sendSnapshot()
                }
            }
        )
        self.delegate = delegate
        session.delegate = delegate
        session.activate()

        let center = NotificationCenter.default
        let container = container
        observers.append(center.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { [weak self] notification in
            // Only this container's contexts.
            guard let context = notification.object as? ModelContext, context.container === container else { return }
            MainActor.assumeIsolated {
                self?.scheduleSnapshot()
            }
        })
        // A unit changed in Settings, or (in iCloud builds) on another device.
        observers.append(center.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let sent = self.sentUnits, sent != SiriSetup.spokenUnits else { return }
                self.scheduleSnapshot()
            }
        })
    }

    func sceneDidBecomeActive() {
        sendSnapshot()
    }

    // MARK: Snapshot

    /// Coalesces a burst of saves into one snapshot.
    private func scheduleSnapshot() {
        pendingSend?.cancel()
        pendingSend = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            self?.sendSnapshot()
        }
    }

    private var canSend: Bool {
        session.activationState == .activated && session.isPaired && session.isWatchAppInstalled
    }

    private func sendSnapshot() {
        let units = SiriSetup.spokenUnits
        guard canSend, let (snapshot, data) = buildSnapshot(units: units) else { return }
        do {
            try session.updateApplicationContext([WatchMessageKey.snapshot: data])
            // Only once it's sent, so a failed send is retried on the next
            // unit change.
            sentUnits = units
        } catch {
            logger.error("Couldn’t send the watch snapshot: \(error.localizedDescription, privacy: .public)")
        }
        pushComplication(snapshot, data: data)
    }

    /// Also pushes the snapshot as a complication update when the watch has
    /// an active complication and its figures changed. watchOS allows about
    /// 50 of these a day (`remainingComplicationUserInfoTransfers`); past
    /// that the application context alone carries the snapshot.
    private func pushComplication(_ snapshot: WatchSnapshot, data: Data) {
        guard session.isComplicationEnabled,
              WatchComplication.needsPush(snapshot, lastPushed: lastPushedFigures) else { return }
        guard session.remainingComplicationUserInfoTransfers > 0 else {
            logger.debug("Complication budget used up; not pushing the snapshot.")
            return
        }
        session.transferCurrentComplicationUserInfo([WatchMessageKey.snapshot: data])
        lastPushedFigures = WatchComplication.Figures(snapshot)
    }

    private func snapshotData(units: SiriAnswers.Units = SiriSetup.spokenUnits) -> Data? {
        buildSnapshot(units: units)?.data
    }

    private func buildSnapshot(units: SiriAnswers.Units) -> (snapshot: WatchSnapshot, data: Data)? {
        do {
            let snapshot = try WatchSnapshotStore.snapshot(
                energyUnit: units.energy,
                weightUnit: units.weight,
                identifier: EntityID.string(for:),
                amountText: \.displayText,
                requestOutcomes: Self.loadLedger().outcomes,
                in: container.mainContext
            )
            return (snapshot, try snapshot.encoded())
        } catch {
            logger.error("Couldn’t build the watch snapshot: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    // MARK: Search

    /// Answers the watch picker's search, or `nil` (an empty reply, so the
    /// watch filters its own list) if the request can't be read.
    private func search(requestData data: Data) -> Data? {
        do {
            let request = try WatchSearchRequest.decode(data)
            let foods = try WatchSnapshotStore.search(
                request.text,
                identifier: EntityID.string(for:),
                amountText: \.displayText,
                in: container.mainContext
            )
            return try WatchSearchReply(requestID: request.id, foods: foods).encoded()
        } catch {
            logger.error("Couldn’t answer a watch search: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    // MARK: Requests

    /// Logs a request unless it was applied before, and returns the reply.
    private func apply(requestData data: Data) -> Data? {
        let reply: WatchLogReply
        do {
            let request = try WatchLogRequest.decode(data)
            var ledger = Self.loadLedger()
            if ledger.contains(request.id) {
                // A retry of a request that got through: logged already.
                reply = WatchLogReply(requestID: request.id, failure: nil)
            } else {
                let context = container.mainContext
                var foodID: PersistentIdentifier?
                var weightID: PersistentIdentifier?
                var entryIDs: [UUID] = []
                var failure: WatchLogFailure?
                var needsEdit = true
                switch request.payload {
                case .food(let id, _): foodID = EntityID.identifier(from: id)
                case .updateWeight(let id, _): weightID = EntityID.identifier(from: id)
                case .weight, .quickCalories: break
                case .undoFood(let requestID):
                    switch ledger.undoLookup(for: requestID) {
                    case .unknown:
                        failure = .undoNotFound
                        needsEdit = false
                    case .nothingToDelete:
                        // The request logged nothing (it failed): nothing
                        // to take back.
                        needsEdit = false
                    case .entries(let syncIDs):
                        entryIDs = syncIDs
                    }
                }
                var loggedEntryIDs: [UUID] = []
                if needsEdit {
                    // No undo manager: like Siri, the watch isn't one of the
                    // windows whose Edit > Undo would reach it.
                    let result = context.edit(undoManager: nil) {
                        request.apply(food: foodID, weight: weightID, entries: entryIDs, in: context)
                    }
                    failure = result.failure
                    loggedEntryIDs = result.loggedEntryIDs
                }
                // `edit` saves without reporting an error. Save again to
                // see one, so a request that didn't reach the store is
                // neither reported as done nor recorded as applied.
                if context.hasChanges {
                    do {
                        try context.save()
                    } catch {
                        logger.error("Couldn’t save a watch request: \(error.localizedDescription, privacy: .public)")
                        context.rollback()
                        failure = .notSaved
                    }
                }
                // Entries are kept for an undo only if the log was saved.
                ledger.record(request.id, failure: failure, entries: failure == nil ? loggedEntryIDs : [])
                Self.saveLedger(ledger)
                reply = WatchLogReply(requestID: request.id, failure: failure)
            }
        } catch WatchMessageError.unsupportedVersion {
            reply = WatchLogReply(requestID: nil, failure: .unsupportedVersion)
        } catch {
            reply = WatchLogReply(requestID: nil, failure: .notSaved)
        }
        return try? reply.encoded()
    }

    private static func loadLedger() -> WatchRequestLedger {
        UserDefaults.standard.data(forKey: ledgerKey).flatMap { try? JSONDecoder().decode(WatchRequestLedger.self, from: $0) } ?? WatchRequestLedger()
    }

    private static func saveLedger(_ ledger: WatchRequestLedger) {
        UserDefaults.standard.set(try? JSONEncoder().encode(ledger), forKey: ledgerKey)
    }

    // MARK: Delegate

    /// A reply handler carried to the main actor. WatchConnectivity allows
    /// calling it from any thread, once.
    struct Reply: @unchecked Sendable {
        let handler: ([String: Any]) -> Void

        func send(_ message: [String: Any]) {
            handler(message)
        }
    }

    /// WatchConnectivity calls this on its own queue. It passes on only
    /// `Data` and the reply handler, so the rest stays off the main actor.
    private final class Delegate: NSObject, WCSessionDelegate, Sendable {
        let stateDidChange: @Sendable () -> Void
        let didReceiveRequest: @Sendable (Data, Reply?) -> Void
        let didReceiveSearch: @Sendable (Data, Reply) -> Void
        let didRequestSnapshot: @Sendable (Reply?) -> Void

        init(
            stateDidChange: @escaping @Sendable () -> Void,
            didReceiveRequest: @escaping @Sendable (Data, Reply?) -> Void,
            didReceiveSearch: @escaping @Sendable (Data, Reply) -> Void,
            didRequestSnapshot: @escaping @Sendable (Reply?) -> Void
        ) {
            self.stateDidChange = stateDidChange
            self.didReceiveRequest = didReceiveRequest
            self.didReceiveSearch = didReceiveSearch
            self.didRequestSnapshot = didRequestSnapshot
        }

        func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
            stateDidChange()
        }

        func sessionDidBecomeInactive(_ session: WCSession) {}

        func sessionDidDeactivate(_ session: WCSession) {
            // The user switched watches: talk to the new one.
            session.activate()
        }

        func sessionWatchStateDidChange(_ session: WCSession) {
            // The watch app was just installed, for example.
            stateDidChange()
        }

        func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
            handle(message, reply: nil)
        }

        func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
            handle(message, reply: Reply(handler: replyHandler))
        }

        func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
            handle(userInfo, reply: nil)
        }

        private func handle(_ message: [String: Any], reply: Reply?) {
            if let data = message[WatchMessageKey.request] as? Data {
                didReceiveRequest(data, reply)
            } else if let data = message[WatchMessageKey.searchRequest] as? Data, let reply {
                didReceiveSearch(data, reply)
            } else if message[WatchMessageKey.snapshotRequest] != nil {
                didRequestSnapshot(reply)
            } else {
                reply?.send([:])
            }
        }
    }
}
#endif
