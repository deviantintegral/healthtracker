import SwiftUI

/// The About pane: version, whether iCloud sync is on and the food data
/// credits.
struct AboutSettingsView: View {
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif

    var body: some View {
        Form {
            Section {
                LabeledContent("Version", value: Bundle.main.displayVersion)
                    .accessibilityIdentifier("settings-version")
                #if !HEALTHTRACKER_CLOUDKIT
                LabeledContent("iCloud Sync", value: "Off")
                    .accessibilityIdentifier("settings-icloud-off")
                #endif
                #if os(iOS)
                NavigationLink("Food Data Sources") {
                    FoodDataSourcesView()
                }
                .accessibilityIdentifier("settings-food-data-sources")
                #else
                Button("Food Data Sources") {
                    openWindow(id: FoodDataSourcesCommands.windowID)
                }
                .accessibilityIdentifier("settings-food-data-sources")
                #endif
            }
        }
    }
}
