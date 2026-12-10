import HealthCore
import HealthStore
import SwiftUI

/// Confirms a restore, then shows its progress and result.
///
/// It shows what the restore writes and that it replaces the app's data,
/// and offers a destructive Restore button. Cancelling changes nothing. For
/// Restore Previous Data it offers every safety copy, newest first.
struct RestoreSheet: View {
    let pending: PendingRestore
    let restore: @MainActor (HealthBackup) async throws -> HealthBackup.Summary

    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase = .confirm
    /// The chosen entry in `pending.choices`.
    @State private var choice = 0

    private var backup: HealthBackup { pending.choices[min(choice, pending.choices.count - 1)] }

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
        let plan = backup.restorePlan
        let summary = plan.records.summary
        return Form {
            Section {
                switch pending.source {
                case .file(let name):
                    LabeledContent("File", value: name)
                        .lineLimit(2)
                        .truncationMode(.middle)
                case .previousData:
                    LabeledContent(
                        "Contents",
                        value: choice == 0
                            ? String(localized: "Your data from before the last restore")
                            : String(localized: "Your data from before an earlier restore")
                    )
                    if pending.choices.count > 1 {
                        Picker("Safety Copy", selection: $choice) {
                            ForEach(pending.choices.indices, id: \.self) { index in
                                Text(savedDate(pending.choices[index])).tag(index)
                            }
                        }
                        .accessibilityIdentifier("restore-safety-copy")
                    }
                }
                LabeledContent("Saved", value: savedDate(backup))
                if let appVersion = summary.appVersion {
                    LabeledContent("App Version", value: appVersion)
                }
            } header: {
                Text(pending.source.isPreviousData ? "Safety Copy" : "Backup File")
            }

            Section("Records") {
                count("Foods", summary.foods)
                count("Meals", summary.meals)
                count("Logged Foods", summary.foodEntries)
                count("Weights", summary.weights)
                count("Calorie Goals", summary.calorieGoals)
                count("Days of Active Energy", summary.activityDays)
            }

            if plan.healthWeights > 0 || plan.unreadable > 0 {
                Section {
                    if plan.healthWeights > 0 {
                        Text("\(plan.healthWeights) weights from Apple Health aren’t restored. Apple Health keeps them, and HealthTracker reads them from there.")
                    }
                    if plan.unreadable > 0 {
                        Label {
                            Text("\(plan.unreadable) records in this backup are damaged and will be skipped.")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                        .accessibilityIdentifier("restore-skipped-warning")
                    }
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
                Text("A safety copy of your current data is saved first. To go back, use Restore Previous Data in Settings > Backup & Restore.")
            }
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("restore-summary")
    }

    private var replaceWarning: String {
        if AppStore.isCloudKitBuild {
            return String(localized: "Restoring replaces all foods, meals, calorie goals and weights you entered in HealthTracker with the backup’s, on this device and on every device signed in to your iCloud account. Weights and Active Energy from Apple Health stay.")
        }
        return String(localized: "Restoring replaces all foods, meals, calorie goals and weights you entered in HealthTracker on this device with the backup’s. Weights and Active Energy from Apple Health stay.")
    }

    private func savedDate(_ backup: HealthBackup) -> String {
        backup.exportedAt?.formatted(date: .abbreviated, time: .shortened) ?? String(localized: "Unknown")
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
            phase = .restored(try await restore(backup))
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
