import SwiftUI
#if os(iOS)
import HealthStore
import HealthSync
import SwiftData
#endif

/// Settings > Apple Health. On iPhone and iPad: connect, per-type status,
/// last sync, first-sync progress and Sync Now. On the Mac, which has no
/// Health store, it explains where Health data comes from.
struct HealthSettingsSection: View {
    var body: some View {
        #if os(iOS)
        HealthConnectionSection()
        #else
        Section {
            LabeledContent("Apple Health", value: String(localized: "Syncs on iPhone and iPad"))
                .accessibilityIdentifier("health-status")
        } footer: {
            #if HEALTHTRACKER_CLOUDKIT
            Text("Apple Health isn’t available on the Mac. Connect it in HealthTracker on your iPhone or iPad: the weights and Active Energy it reads arrive here through iCloud, and what you log here is written to Apple Health from there.")
            #else
            Text("Apple Health isn’t available on the Mac. Connect it in HealthTracker on your iPhone or iPad. iCloud sync is off in this build, so Apple Health data won’t reach this Mac.")
            #endif
        }
        #endif
    }
}

#if os(iOS)
private struct HealthConnectionSection: View {
    /// Optional, so previews and tests without a coordinator don't crash.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?

    /// Whether any Active Energy has arrived. HealthKit hides whether the
    /// user allowed reading, so no data is all the app can report.
    @Query(HealthConnectionSection.anyActivity) private var activity: [DailyActivity]

    private static var anyActivity: FetchDescriptor<DailyActivity> {
        var descriptor = FetchDescriptor<DailyActivity>()
        descriptor.fetchLimit = 1
        return descriptor
    }

    var body: some View {
        Section {
            if let healthSync, healthSync.isAvailable {
                connection(healthSync)
            } else {
                LabeledContent("Apple Health", value: String(localized: "Not available on this device"))
                    .accessibilityIdentifier("health-status")
            }
        } footer: {
            Text("HealthTracker reads weight and Active Energy from Apple Health, and writes the weights and food you log. To stop syncing, turn off HealthTracker’s access in the Health app.")
        }
    }

    @ViewBuilder
    private func connection(_ healthSync: HealthSyncCoordinator) -> some View {
        LabeledContent("Status", value: statusSummary(healthSync))
            .accessibilityIdentifier("health-status")

        if healthSync.isConnected {
            ForEach(HealthSyncCoordinator.Category.allCases) { category in
                LabeledContent(category.title, value: statusText(category, in: healthSync))
                    .accessibilityIdentifier("health-status-\(category.rawValue)")
                if category == .activeEnergy, hasNoActiveEnergy(in: healthSync) {
                    Text("Either nothing is recorded yet, or reading Active Energy is turned off. To check, open the Health app, tap your profile, then Apps > HealthTracker.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("health-no-data-help")
                }
            }
            LabeledContent("Last Sync", value: healthSync.lastSyncDate?.formatted(date: .abbreviated, time: .shortened) ?? String(localized: "Never"))
                .accessibilityIdentifier("health-last-sync")
            if let progress = healthSync.firstSyncProgress {
                FirstSyncProgressView(progress: progress)
                    .accessibilityIdentifier("health-sync-progress")
            }
            Button("Sync Now") {
                Task { await healthSync.syncNow() }
            }
            .disabled(healthSync.isSyncing)
            .accessibilityIdentifier("health-sync-now")
        } else {
            Button("Connect Apple Health") {
                Task { await healthSync.connect() }
            }
            .accessibilityIdentifier("health-connect")
        }

        if let error = healthSync.lastError {
            Text(error.localizedDescription)
                .font(.footnote)
                .foregroundStyle(.red)
                .accessibilityIdentifier("health-error")
        }
    }

    private func statusSummary(_ healthSync: HealthSyncCoordinator) -> String {
        if healthSync.isSyncing { return String(localized: "Syncing…") }
        return healthSync.isConnected ? String(localized: "Connected") : String(localized: "Not connected")
    }

    /// Never says "denied": read permission can't be detected, and write
    /// permission the user turned off says so plainly.
    private func statusText(_ category: HealthSyncCoordinator.Category, in healthSync: HealthSyncCoordinator) -> String {
        switch healthSync.statuses[category] ?? .notConnected {
        case .notConnected:
            return String(localized: "Not connected")
        case .notAllowed:
            return String(localized: "Writing turned off in Apple Health")
        case .connected:
            if category == .activeEnergy, hasNoActiveEnergy(in: healthSync) {
                return String(localized: "No data from Apple Health")
            }
            return String(localized: "Connected")
        }
    }

    /// Whether Active Energy is connected and synced, yet none has arrived:
    /// either nothing is recorded, or reading it is turned off, which
    /// HealthKit doesn't reveal.
    private func hasNoActiveEnergy(in healthSync: HealthSyncCoordinator) -> Bool {
        healthSync.statuses[.activeEnergy] == .connected && healthSync.lastSyncDate != nil && activity.isEmpty
    }
}

private struct FirstSyncProgressView: View {
    let progress: SyncProgress

    var body: some View {
        if progress.total > 0 {
            ProgressView(value: Double(min(progress.completed, progress.total)), total: Double(progress.total)) {
                Text(title)
            }
        } else {
            ProgressView { Text(title) }
        }
    }

    private var title: String {
        switch progress.phase {
        case .deletions: String(localized: "First sync: removing deleted records…")
        case .writes: String(localized: "First sync: writing to Apple Health…")
        case .weights: String(localized: "First sync: reading weights…")
        case .activeEnergy: String(localized: "First sync: reading Active Energy…")
        }
    }
}

private extension HealthSyncCoordinator.Category {
    var title: String {
        switch self {
        case .weight: String(localized: "Weight")
        case .activeEnergy: String(localized: "Active Energy")
        case .nutrition: String(localized: "Nutrition")
        }
    }
}

#Preview("Not connected (fake Health)") {
    let container = AppStore.makeContainer(.inMemory)
    Form { HealthSettingsSection() }
        .modelContainer(container)
        .environment(HealthSyncCoordinator.make(
            container: container,
            arguments: [AppStore.uiTestingArgument, HealthSyncCoordinator.fakeHealthArgument]
        ))
}

#Preview("No coordinator") {
    Form { HealthSettingsSection() }
        .modelContainer(AppStore.makeContainer(.inMemory))
}
#endif
