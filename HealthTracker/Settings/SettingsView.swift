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
        }
        .frame(width: 460, height: 340)
        .adoptsUndoManagerForModelContext()
        #else
        NavigationStack {
            Form {
                GeneralSettingsSection()
                SyncSettingsSection()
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

/// General settings. Feature plans add their preferences here.
struct GeneralSettingsSection: View {
    var body: some View {
        Section("About") {
            LabeledContent("Version", value: Bundle.main.marketingVersion)
        }
        #if DEBUG
        DeveloperSettingsSection()
        #endif
    }
}

private extension Bundle {
    var marketingVersion: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
}
