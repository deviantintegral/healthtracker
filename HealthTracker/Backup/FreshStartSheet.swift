import HealthStore
import SwiftUI

/// Confirms Fresh Start, then shows its progress and result.
///
/// It lists what is erased, says a safety copy is saved first and how to
/// get it back, and offers a destructive Erase All Data button (at the end
/// of the form on iPhone and iPad, in the bottom bar on the Mac). Cancelling
/// changes nothing. With `showsHealthOption` (iPhone and iPad with Apple
/// Health connected) it adds "Also remove from Apple Health", off each time
/// the sheet opens; everywhere else Fresh Start leaves Health alone.
struct FreshStartSheet: View {
    let showsHealthOption: Bool
    /// Runs Fresh Start; the argument says whether to remove HealthTracker's
    /// samples from Apple Health too.
    let erase: @MainActor (Bool) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase = .confirm
    @State private var removingHealthSamples = false

    private enum Phase {
        case confirm
        case erasing
        case erased
        case failed(message: String)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Fresh Start")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { toolbar }
        }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 440, minHeight: 420, idealHeight: 480)
        #endif
        .interactiveDismissDisabled(isErasing)
    }

    private var isErasing: Bool {
        if case .erasing = phase { return true }
        return false
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .confirm:
            confirmation
        case .erasing:
            ProgressView("Erasing…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("fresh-start-progress")
        case .erased:
            ContentUnavailableView {
                Label("Data Erased", systemImage: "checkmark.circle")
            } description: {
                Text(erasedDescription)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("fresh-start-result")
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn’t Start Fresh", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("fresh-start-error")
        }
    }

    private var confirmation: some View {
        Form {
            Section {
                Label("Foods and recipes", systemImage: "fork.knife")
                Label("Meals and logged foods", systemImage: "list.bullet")
                Label("Weights you entered", systemImage: "figure.arms.open")
                Label("Calorie goals", systemImage: "target")
                Label("Active Energy", systemImage: "flame")
            } header: {
                Text("Erased")
            } footer: {
                Text("Weights from Apple Health stay, and settings such as display units are kept.")
            }

            if showsHealthOption {
                Section {
                    Toggle("Also remove from Apple Health", isOn: $removingHealthSamples)
                        .accessibilityIdentifier("fresh-start-health-toggle")
                } footer: {
                    Text(healthFooter)
                        .accessibilityIdentifier("fresh-start-health-footer")
                }
            }

            Section {
                Label {
                    Text(eraseWarning)
                } icon: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .accessibilityIdentifier("fresh-start-warning")
            } footer: {
                Text("A safety copy of your current data is saved first. Restore Previous Data brings it all back.")
            }

            #if os(iOS)
            // At the end of the form, not in the bar's trailing spot, where
            // Save usually is. The Mac's button is in the sheet's bottom
            // bar, apart from Cancel.
            Section {
                eraseButton
            }
            #endif
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("fresh-start-summary")
    }

    private var healthFooter: String {
        if removingHealthSamples {
            return String(localized: "The weights and food HealthTracker wrote to Apple Health are removed from it too. Restore Previous Data writes them back.")
        }
        return String(localized: "Nothing in Apple Health changes. What HealthTracker wrote there stays, and you can delete it in the Health app.")
    }

    private var eraseWarning: String {
        if AppStore.isCloudKitBuild {
            return String(localized: "Fresh Start erases all of this on this device and on every device signed in to your iCloud account.")
        }
        return String(localized: "Fresh Start erases all of this on this device.")
    }

    private var erasedDescription: String {
        #if os(macOS)
        return String(localized: "HealthTracker is empty. To get your data back, choose File > Restore Previous Data.")
        #else
        if removingHealthSamples {
            return String(localized: "HealthTracker is empty, and what it wrote to Apple Health is removed at the next sync. To get it all back, use Restore Previous Data in Settings > Backup & Restore.")
        }
        return String(localized: "HealthTracker is empty. To get your data back, use Restore Previous Data in Settings > Backup & Restore.")
        #endif
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        switch phase {
        case .confirm:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
                    .accessibilityIdentifier("fresh-start-cancel")
            }
            #if os(macOS)
            ToolbarItem(placement: .destructiveAction) {
                eraseButton
            }
            #endif
        case .erasing:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {}
                    .disabled(true)
            }
        case .erased, .failed:
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .accessibilityIdentifier("fresh-start-done")
            }
        }
    }

    private var eraseButton: some View {
        Button(role: .destructive) {
            Task { await runFreshStart() }
        } label: {
            Text("Erase All Data")
                #if os(iOS)
                // Centred across the form's row.
                .frame(maxWidth: .infinity)
                #endif
        }
        .accessibilityIdentifier("fresh-start-confirm")
    }

    private func runFreshStart() async {
        // Only offered when the toggle is shown; otherwise Health is kept.
        let removing = showsHealthOption && removingHealthSamples
        phase = .erasing
        do {
            try await erase(removing)
            phase = .erased
        } catch BackupServiceError.safetyBackupFailed {
            phase = .failed(message: String(localized: "HealthTracker couldn’t save a safety copy of your current data, so nothing was erased. Free up some storage, then try again."))
        } catch {
            phase = .failed(message: String(localized: "Your data hasn’t changed. Try again."))
        }
    }
}
