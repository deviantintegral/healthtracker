import HealthCore
import HealthStore
import SwiftUI

/// Confirms a restore, then shows its progress and result.
///
/// It shows what the backup holds and that it replaces all current data,
/// and offers a destructive Restore button. Cancelling changes nothing.
struct RestoreSheet: View {
    let pending: PendingRestore
    let restore: @MainActor (HealthBackup) async throws -> HealthBackup.Summary

    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase = .confirm

    private enum Phase {
        case confirm
        case restoring
        case restored(HealthBackup.Summary)
        case failed(title: String, message: String)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { toolbar }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 440, minHeight: 420, idealHeight: 480)
        #endif
        .interactiveDismissDisabled(isRestoring)
    }

    private var title: String {
        switch pending.source {
        case .file: String(localized: "Restore from Backup")
        case .previousData: String(localized: "Restore Previous Data")
        }
    }

    private var isRestoring: Bool {
        if case .restoring = phase { return true }
        return false
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .confirm:
            confirmation
        case .restoring:
            ProgressView("Restoring…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("restore-progress")
        case .restored(let summary):
            ContentUnavailableView {
                Label("Data Restored", systemImage: "checkmark.circle")
            } description: {
                Text(restoredDescription(summary))
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("restore-result")
        case .failed(let title, let message):
            ContentUnavailableView {
                Label(title, systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("restore-error")
        }
    }

    private var confirmation: some View {
        let summary = pending.backup.summary
        return Form {
            Section {
                switch pending.source {
                case .file(let name):
                    LabeledContent("File", value: name)
                        .lineLimit(2)
                        .truncationMode(.middle)
                case .previousData:
                    LabeledContent("Contents", value: String(localized: "Your data from before the last restore"))
                }
                LabeledContent("Saved", value: summary.exportedAt?.formatted(date: .abbreviated, time: .shortened) ?? String(localized: "Unknown"))
                if let appVersion = summary.appVersion {
                    LabeledContent("App Version", value: appVersion)
                }
            } header: {
                Text(pending.source.isPreviousData ? "Safety Copy" : "Backup File")
            }

            Section("Records") {
                count("Foods", summary.foods)
                count("Meals", summary.meals)
                count("Food Entries", summary.foodEntries)
                count("Weights", summary.weights)
                count("Calorie Goals", summary.calorieGoals)
                count("Days of Active Energy", summary.activityDays)
            }

            if pending.isNewerThanApp {
                Section {
                    Label {
                        Text("This backup was made by a newer version of HealthTracker. Anything this version doesn’t know about will be left out. Update HealthTracker first to restore everything.")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    .accessibilityIdentifier("restore-newer-warning")
                }
            }

            Section {
                Label {
                    Text(replaceWarning)
                } icon: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundStyle(.red)
                }
                .accessibilityIdentifier("restore-replace-warning")
            } footer: {
                Text("A safety copy of your current data is saved first. To go back, use Restore Previous Data in Settings > Data.")
            }
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("restore-summary")
    }

    private var replaceWarning: String {
        if AppStore.isCloudKitBuild {
            return String(localized: "Restoring replaces all foods, meals, weights, goals and activity in HealthTracker with the backup’s, on this device and on every device signed in to your iCloud account.")
        }
        return String(localized: "Restoring replaces all foods, meals, weights, goals and activity in HealthTracker on this device with the backup’s.")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        switch phase {
        case .confirm:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
                    .accessibilityIdentifier("restore-cancel")
            }
            ToolbarItem(placement: .destructiveAction) {
                Button("Restore", role: .destructive) {
                    Task { await runRestore() }
                }
                .accessibilityIdentifier("restore-confirm")
            }
        case .restoring:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {}
                    .disabled(true)
            }
        case .restored, .failed:
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .accessibilityIdentifier("restore-done")
            }
        }
    }

    private func count(_ title: LocalizedStringKey, _ value: Int) -> some View {
        LabeledContent(title) {
            Text(value, format: .number)
        }
    }

    private func restoredDescription(_ summary: HealthBackup.Summary) -> String {
        let foods = summary.foods.formatted()
        let meals = summary.meals.formatted()
        let weights = summary.weights.formatted()
        #if os(iOS)
        return String(localized: "HealthTracker now holds \(foods) foods, \(meals) meals and \(weights) weights from the backup. Apple Health catches up at the next sync.")
        #else
        return String(localized: "HealthTracker now holds \(foods) foods, \(meals) meals and \(weights) weights from the backup.")
        #endif
    }

    private func runRestore() async {
        phase = .restoring
        do {
            phase = .restored(try await restore(pending.backup))
        } catch BackupServiceError.safetyBackupFailed {
            phase = .failed(
                title: String(localized: "Restore Didn’t Start"),
                message: String(localized: "HealthTracker couldn’t save a safety copy of your current data, so nothing was changed. Free up some storage, then try again.")
            )
        } catch {
            phase = .failed(
                title: String(localized: "Restore Failed"),
                message: String(localized: "Your data hasn’t changed. Try again, or choose another backup.")
            )
        }
    }
}

private extension PendingRestore.Source {
    var isPreviousData: Bool {
        if case .previousData = self { return true }
        return false
    }
}
