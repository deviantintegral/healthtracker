import SwiftUI

/// Shared settings content: a tabbed Settings window on macOS (⌘,) and a
/// sheet presented from Today on iOS.
struct SettingsView: View {
    #if os(iOS)
    @Environment(\.dismiss) private var dismiss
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
        }
        .frame(width: 480, height: 520)
        .adoptsUndoManagerForModelContext()
        #else
        NavigationStack {
            Form {
                GeneralSettingsSection()
                SyncSettingsSection()
                HealthSettingsSection()
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #endif
    }
}

/// General settings: calorie goal, units and app information.
struct GeneralSettingsSection: View {
    var body: some View {
        GoalSettingsSection()
        UnitsSettingsSection()
        Section("About") {
            LabeledContent("Version", value: Bundle.main.marketingVersion)
        }
    }
}

private extension Bundle {
    var marketingVersion: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
}
