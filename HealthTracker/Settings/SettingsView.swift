import HealthCore
import HealthStore
import SwiftUI

/// Shared settings content: a tabbed Settings window on macOS (⌘,) and a
/// sheet presented from Today on iOS. Data has its own tab on macOS and
/// the last section on iOS. Debug builds without iCloud add Developer after
/// Data.
struct SettingsView: View {
    #if os(iOS)
    @Environment(\.dismiss) private var dismiss
    /// Optional, so previews without one don't crash.
    @Environment(ReminderRouter.self) private var reminderRouter: ReminderRouter?
    /// Optional too. Show Welcome and Tips Again closes this sheet so
    /// RootView can present the welcome.
    @Environment(Onboarding.self) private var onboarding: Onboarding?
    #endif
    /// Set by Settings > Data; `backupFlow` runs it in this window.
    @State private var dataAction: DataAction?
    #if DEBUG && !HEALTHTRACKER_CLOUDKIT
    /// Settings > Developer > Sample Data; `sampleDataFlow` runs it.
    @State private var sampleDataRequested = false
    @State private var isFillingSampleData = false
    #endif

    var body: some View {
        #if os(macOS)
        TabView {
            Tab("General", systemImage: "gearshape") {
                Form { GeneralSettingsSection() }
                    .formStyle(.grouped)
            }
            Tab("Sync", systemImage: "icloud") {
                Form { SyncSettingsSection() }
                    .formStyle(.grouped)
            }
            Tab("Apple Health", systemImage: "heart") {
                Form { HealthSettingsSection() }
                    .formStyle(.grouped)
            }
            Tab("Data", systemImage: "externaldrive") {
                Form {
                    DataSettingsSection(request: $dataAction)
                    #if DEBUG && !HEALTHTRACKER_CLOUDKIT
                    DeveloperSettingsSection(request: $sampleDataRequested, isFilling: isFillingSampleData)
                    #endif
                }
                .formStyle(.grouped)
                .backupFlow(request: $dataAction)
                #if DEBUG && !HEALTHTRACKER_CLOUDKIT
                .sampleDataFlow(request: $sampleDataRequested, isFilling: $isFillingSampleData)
                #endif
            }
            Tab("Food Data", systemImage: "leaf") {
                FoodDataSourcesView()
            }
        }
        .frame(width: 480, height: 520)
        #else
        NavigationStack {
            Form {
                GeneralSettingsSection()
                SyncSettingsSection()
                HealthSettingsSection()
                RemindersSettingsSection()
                DataSettingsSection(request: $dataAction)
                #if DEBUG && !HEALTHTRACKER_CLOUDKIT
                DeveloperSettingsSection(request: $sampleDataRequested, isFilling: isFillingSampleData)
                #endif
            }
            .accessibilityIdentifier("settings-form")
            .backupFlow(request: $dataAction)
            #if DEBUG && !HEALTHTRACKER_CLOUDKIT
            .sampleDataFlow(request: $sampleDataRequested, isFilling: $isFillingSampleData)
            #endif
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        // A tapped reminder closes Settings, wherever it was opened from,
        // so the reminder's form can open.
        .onAppear {
            reminderRouter?.openSettingsSheets += 1
            closeForTappedReminder()
        }
        .onDisappear { reminderRouter?.openSettingsSheets -= 1 }
        .onChange(of: reminderRouter?.pending) { closeForTappedReminder() }
        .onChange(of: onboarding?.welcomeRequested) {
            if onboarding?.welcomeRequested == true { dismiss() }
        }
        #endif
    }
}

#if os(iOS)
extension SettingsView {
    private func closeForTappedReminder() {
        if reminderRouter?.pending != nil { dismiss() }
    }
}
#endif

/// General settings: calorie goal, units and app information.
struct GeneralSettingsSection: View {
    /// Loaded by the Weight Goal section; the Daily Goal warnings read it too.
    @State private var weightGoalStatus: WeightGoalStatus?
    /// Optional, so previews without one don't crash.
    @Environment(Onboarding.self) private var onboarding: Onboarding?

    var body: some View {
        GoalSettingsSection(status: weightGoalStatus)
        WeightGoalSettingsSection(status: $weightGoalStatus)
        ProfileSettingsSection()
        UnitsSettingsSection()
        Section {
            LabeledContent("Version", value: Bundle.main.displayVersion)
                .accessibilityIdentifier("settings-version")
            #if os(iOS)
            // On the Mac it has its own Settings tab and Help menu item.
            NavigationLink("Food Data Sources") {
                FoodDataSourcesView()
            }
            .accessibilityIdentifier("settings-food-data-sources")
            #endif
            Button("Show Welcome and Tips Again") {
                onboarding?.showWelcomeAndTipsAgain()
            }
            .accessibilityIdentifier("settings-show-welcome")
        } header: {
            Text("About")
        } footer: {
            MedicalDisclaimer()
                .accessibilityIdentifier("settings-disclaimer")
        }
    }
}

extension Bundle {
    /// The app's marketing version, such as "0.1.0".
    var marketingVersion: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    /// The version as shown to the user: the marketing version, followed by
    /// the commit hash in Debug builds, such as "0.1.0 (abc1234-dirty)".
    /// Backups record `marketingVersion`, not this.
    var displayVersion: String {
        BuildVersion.display(
            marketingVersion: marketingVersion,
            commit: object(forInfoDictionaryKey: "HTGitCommit") as? String
        )
    }
}
