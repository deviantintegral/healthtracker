#if DEBUG && !HEALTHTRACKER_CLOUDKIT
import HealthStore
import SwiftData
import SwiftUI

/// Settings > Developer: fills the app with `DemoData` (about seven months
/// of meals, weights, goals and Active Energy) for demos, screenshots and
/// manual testing.
///
/// Debug builds without iCloud only. Release builds don't compile it, and
/// CloudKit builds would mirror the sample data to every device on the
/// account, where an iPhone connected to Apple Health could write it to
/// Health.
///
/// Filling replaces all data, after a confirmation, in this order:
/// 1. iPhone and iPad: turns Apple Health sync off on this device, so no
///    sample meal or weight reaches Health.
/// 2. Fresh Start with Health kept: a safety copy, then an empty store, with
///    no Health deletions queued for the real samples.
/// 3. Generates the data relative to today, in one save.
///
/// The way back is Fresh Start, then Restore Previous Data with the copy
/// from before the sample data, then Connect Apple Health.
struct DeveloperSettingsSection: View {
    @Environment(\.modelContext) private var modelContext
    #if os(iOS)
    /// Optional: previews have no coordinator.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?
    #endif

    @State private var confirmationShown = false
    @State private var isFilling = false
    @State private var message: BackupMessage?

    var body: some View {
        Section {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sample Data")
                    Text("Replace all data with seven months of generated meals, weights and Active Energy.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if isFilling {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityIdentifier("developer-fill-progress")
                }
                Button("Fill…", role: .destructive) { confirmationShown = true }
                    .buttonStyle(.bordered)
                    .disabled(isFilling)
                    .accessibilityLabel("Fill with Sample Data")
                    .accessibilityIdentifier("developer-fill-sample-data")
            }
            .alert("Replace All Data with Sample Data?", isPresented: $confirmationShown) {
                Button("Fill with Sample Data", role: .destructive) {
                    Task { await fill() }
                }
                .accessibilityIdentifier("developer-fill-confirm")
                Button("Cancel", role: .cancel) {}
                    .accessibilityIdentifier("developer-fill-cancel")
            } message: {
                Text(Self.confirmationText)
            }
        } header: {
            Text("Developer")
        } footer: {
            Text("Shown in Debug builds only.")
        }
        // Read the presentation state in the body (issue #34).
        .observes(confirmationShown)
        .alert(
            message?.title ?? "",
            isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } }),
            presenting: message
        ) { _ in
            Button("OK") {}
                .accessibilityIdentifier("developer-fill-ok")
        } message: { message in
            Text(message.message)
        }
    }

    private static var wayBack: String {
        #if os(iOS)
        String(localized: "To get your data back, use Fresh Start, then Restore Previous Data and choose the copy from before the sample data, then connect Apple Health again.")
        #else
        String(localized: "To get your data back, use Fresh Start, then Restore Previous Data and choose the copy from before the sample data.")
        #endif
    }

    private static var confirmationText: String {
        #if os(iOS)
        String(localized: "All foods, meals, goals, the weights you entered and Active Energy are replaced. A safety copy is saved first. Apple Health sync is turned off on this device, so the sample data stays out of Health.") + " " + wayBack
        #else
        String(localized: "All foods, meals, goals, the weights you entered and Active Energy are replaced. A safety copy is saved first.") + " " + wayBack
        #endif
    }

    /// Turns off Health sync, runs Fresh Start with Health kept, then
    /// generates the data. Stops before changing any data if the safety
    /// copy can't be saved.
    private func fill() async {
        isFilling = true
        defer { isFilling = false }
        // Pending edits go into the safety copy.
        try? modelContext.save()

        #if os(iOS)
        if let healthSync {
            do {
                try await healthSync.disconnect()
            } catch {
                message = BackupMessage(
                    title: String(localized: "Couldn’t Turn Off Apple Health"),
                    message: String(localized: "Sync with Apple Health couldn’t be turned off, so nothing was changed. Try again.")
                )
                return
            }
        }
        #endif

        let container = modelContext.container
        let safetyBackups = BackupFiles.safetyBackups
        let appVersion = Bundle.main.marketingVersion
        do {
            // Off the main actor, as `backupFlow` does.
            try await Task.detached {
                let service = BackupService(modelContainer: container, safetyBackups: safetyBackups, appVersion: appVersion)
                try await service.freshStart(removingHealthSamples: false)
            }.value
        } catch {
            message = BackupMessage(
                title: String(localized: "Nothing Changed"),
                message: String(localized: "HealthTracker couldn’t save a safety copy of your data, so it didn’t replace it.")
            )
            return
        }

        do {
            try await Task.detached {
                let context = ModelContext(container)
                context.autosaveEnabled = false
                try DemoData.seed(into: context)
            }.value
            message = BackupMessage(title: String(localized: "Sample Data Added"), message: Self.wayBack)
        } catch {
            message = BackupMessage(
                title: String(localized: "Couldn’t Add Sample Data"),
                message: String(localized: "Your data was erased, but the sample data couldn’t be made. Restore Previous Data brings your data back.")
            )
        }
        // Clears every window's undo stack and refreshes Settings > Data, as
        // after a restore.
        NotificationCenter.default.post(name: .healthTrackerDataRestored, object: nil)
    }
}
#endif
