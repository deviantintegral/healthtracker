import Foundation
import HealthCore
import HealthStore
import os
import SwiftData
#if os(iOS)
import UIKit
import UserNotifications
#endif

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "PendingScans")

/// Runs this device's queued label scans, one at a time, and stores each
/// result on its pending scan for the user to review. Only the device that
/// took a scan's photos runs it; the result syncs to the others.
///
/// It runs while the app is open, starting when a scan is queued, at
/// launch and when the app becomes active. On iOS, leaving the app asks for
/// extra background time to finish the scan in progress; a scan the system
/// stops waits for the next launch, and a notification says when one
/// finishes in the background. Results are AI output: nothing here saves a
/// food or changes one.
@MainActor
final class PendingScanRunner {
    static private(set) var shared: PendingScanRunner?

    private let context: ModelContext
    private var isRunning = false
    /// Scans this run has started, so one left `scanning` by a run that
    /// was stopped (the app quit) is started again.
    private var started = Set<PersistentIdentifier>()
    #if os(iOS)
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var isInBackground = false
    #endif

    private init(container: ModelContainer) {
        // The windows' context, so their lists update as scans finish.
        context = container.mainContext
    }

    static func start(container: ModelContainer) {
        let runner = PendingScanRunner(container: container)
        shared = runner
        runner.runWaitingScans()
    }

    /// Runs any waiting scans from this device. Safe to call often.
    func runWaitingScans() {
        guard !isRunning else { return }
        isRunning = true
        Task {
            await runAll()
            isRunning = false
            #if os(iOS)
            endBackgroundTask()
            #endif
        }
    }

    private func runAll() async {
        clearMatchingChecks()
        while let scan = nextScan() {
            await run(scan)
        }
    }

    /// Drops every ready correction whose label matches its food, so To
    /// Review lists only checks that need the user. It covers checks read
    /// on another device, which sync here ready. It runs before the pass
    /// starts a scan, so it never deletes one this pass holds (only ready
    /// scans clear, and a scan this pass runs isn't ready until it
    /// finishes). Not a user edit: nothing to undo.
    private func clearMatchingChecks() {
        let scans = (try? context.fetch(PendingScan.newestFirst)) ?? []
        var cleared = false
        for scan in scans where scan.clearIfLabelMatches(in: context) {
            cleared = true
        }
        if cleared { save() }
    }

    /// The oldest scan this device should run: waiting, or left scanning by
    /// a run that stopped.
    private func nextScan() -> PendingScan? {
        let deviceID = ScanDevice.id
        let scans = (try? context.fetch(PendingScan.newestFirst)) ?? []
        return scans.reversed().first { scan in
            guard scan.runs(on: deviceID), scan.hasPhotos else { return false }
            switch scan.state {
            case .waiting: return true
            case .scanning: return !started.contains(scan.persistentModelID)
            case .ready, .failed: return false
            }
        }
    }

    private func run(_ scan: PendingScan) async {
        let id = scan.persistentModelID
        started.insert(id)
        scan.begin()
        save()
        let photos = ScanPhotoData.photos(of: scan)
        // A scan with no barcode (No Barcode) and no food may show one in its
        // photos: look for it while the label is read, so the new food
        // keeps it and the next scan finds it.
        let photoBarcode = scan.barcode == nil && !scan.isCorrection
            ? Task { await BarcodeReader.gtin(in: photos) }
            : nil
        let result = await LabelScanService.result(of: photos)
        let barcode = await photoBarcode?.value
        // The user may have dismissed it, or undone queueing it, meanwhile.
        guard let live = try? context.fetch(FetchDescriptor<PendingScan>(predicate: #Predicate { $0.persistentModelID == id })).first,
              live.state == .scanning
        else { return }
        live.finish(with: result, photoBarcode: barcode)
        // A check that agrees with its food has nothing to review: clear it
        // (and don't notify).
        if live.clearIfLabelMatches(in: context) {
            save()
            return
        }
        save()
        #if os(iOS)
        if isInBackground {
            notifyFinished(live)
        }
        #endif
    }

    private func save() {
        do {
            try context.save()
        } catch {
            logger.error("Couldn’t save a pending scan: \(error, privacy: .public)")
        }
    }

    #if os(iOS)
    /// Asks for time to finish the scan in progress when the app leaves the
    /// foreground.
    func sceneDidEnterBackground() {
        isInBackground = true
        guard isRunning, backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Read label") { [weak self] in
            MainActor.assumeIsolated {
                self?.endBackgroundTask()
            }
        }
    }

    func sceneDidBecomeActive() {
        isInBackground = false
        runWaitingScans()
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    /// A quiet notification that a label is ready for review. Provisional
    /// authorization delivers it to Notification Center without asking.
    private func notifyFinished(_ scan: PendingScan) {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Label Read")
        if let name = scan.draft?.label.name, !name.isEmpty {
            content.body = String(localized: "\(name) is ready to review in Foods.")
        } else {
            content.body = String(localized: "A scanned label is ready to review in Foods.")
        }
        let request = UNNotificationRequest(identifier: "pending-scan-\(UUID().uuidString)", content: content, trigger: nil)
        Task {
            let center = UNUserNotificationCenter.current()
            _ = try? await center.requestAuthorization(options: [.provisional, .alert])
            try? await center.add(request)
        }
    }
    #endif
}
