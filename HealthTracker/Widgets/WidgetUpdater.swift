import Foundation
import HealthCore
import HealthStore
import os
import SwiftData
import WidgetKit

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "Widgets")

/// Keeps the Calories widget's file current, on iPhone, iPad and Mac, and
/// reloads the widget when what it shows changes (HealthCore's
/// `WidgetSnapshot.replaces`). The only writer of that file.
///
/// It looks at the store at launch and after any save in the app's container
/// (logging, undo, Siri, the watch, Apple Health, a restore), an iCloud merge,
/// a new day, a changed clock or time zone, or a changed energy unit. On iOS
/// also when the app becomes active or goes to the background.
@MainActor
final class WidgetUpdater {
    private let container: ModelContainer
    private let url: URL
    private let debounce: Duration
    private let now: () -> Date
    private let reload: () -> Void
    private var observers: [any NSObjectProtocol] = []
    private var pending: Task<Void, Never>?
    private var writtenUnit: EnergyUnit?

    /// Whether bursts of saves are grouped. Not while an iOS app is in the
    /// background: iOS may suspend it before a delayed write.
    #if os(iOS)
    private var groupsSaves = false
    #else
    private let groupsSaves = true
    #endif

    /// `nil` when the widget's file can't be reached (see
    /// `WidgetSnapshotFile.url`), and in UI tests, whose store isn't the
    /// user's.
    static func make(container: ModelContainer) -> WidgetUpdater? {
        guard !ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument),
              let url = WidgetSnapshotFile.url
        else { return nil }
        return WidgetUpdater(container: container, url: url) {
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshotFile.widgetKind)
        }
    }

    init(
        container: ModelContainer,
        url: URL,
        debounce: Duration = .milliseconds(500),
        now: @escaping () -> Date = { .now },
        reload: @escaping () -> Void
    ) {
        self.container = container
        self.url = url
        self.debounce = debounce
        self.now = now
        self.reload = reload
    }

    func start() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        let container = container
        observers.append(center.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { [weak self] notification in
            // Only this container's contexts.
            guard let context = notification.object as? ModelContext, context.container === container else { return }
            MainActor.assumeIsolated { self?.updateSoon() }
        })
        // iCloud merges may not post `didSave`.
        for name in [Notification.Name.NSPersistentStoreRemoteChange, .NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateSoon() }
            })
        }
        // The energy unit, changed in Settings or on another device.
        observers.append(center.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.writtenUnit != EnergyUnit.current else { return }
                self.updateSoon()
            }
        })
        update()
    }

    #if os(iOS)
    /// Reloads even when the file is right, in case the widget missed it: it
    /// can't read the file between a restart and the first unlock, and iOS
    /// may put off a reload asked for in the background. Reloads while the
    /// app is in front don't count against the widget's daily budget.
    func sceneDidBecomeActive() {
        groupsSaves = true
        update(alwaysReloads: true)
    }

    /// Writes at once: people look at the widget right after leaving the app.
    func sceneDidEnterBackground() {
        groupsSaves = false
        update()
    }
    #endif

    /// Always after the current save has finished, so the store can be read.
    private func updateSoon() {
        pending?.cancel()
        let delay = groupsSaves ? debounce : nil
        pending = Task { [weak self] in
            if let delay {
                try? await Task.sleep(for: delay)
            }
            guard !Task.isCancelled else { return }
            self?.update()
        }
    }

    /// Writes today's figures and reloads the widget, if it would show
    /// anything new.
    func update(alwaysReloads: Bool = false) {
        pending?.cancel()
        pending = nil
        let unit = EnergyUnit.current
        do {
            // A new context each time: the main one may not have merged what
            // Apple Health or iCloud just saved, and nothing asks again.
            let snapshot = try WidgetSnapshotStore.snapshot(now: now(), energyUnit: unit, in: ModelContext(container))
            let isNew = snapshot.replaces(WidgetSnapshotFile.load(from: url))
            if isNew {
                try WidgetSnapshotFile.save(snapshot, to: url)
            }
            if isNew || alwaysReloads {
                reload()
            }
            writtenUnit = unit
        } catch {
            logger.error("Couldn’t update the widget: \(error.localizedDescription, privacy: .public)")
        }
    }
}
