import SwiftUI

/// The About pane: version and build, whether iCloud sync is on, the food data
/// credits, What's New, Show Tips, Show Welcome and Tips Again and the medical
/// disclaimer.
struct AboutSettingsView: View {
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif
    /// Optional, so previews without one don't crash.
    @Environment(Onboarding.self) private var onboarding: Onboarding?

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
                NavigationLink("What’s New") {
                    WhatsNewView()
                }
                .accessibilityIdentifier("settings-whats-new")
                NavigationLink("Food Data Sources") {
                    FoodDataSourcesView()
                }
                .accessibilityIdentifier("settings-food-data-sources")
                #else
                Button("What’s New") {
                    openWindow(id: WhatsNewCommands.windowID)
                }
                .accessibilityIdentifier("settings-whats-new")
                Button("Food Data Sources") {
                    openWindow(id: FoodDataSourcesCommands.windowID)
                }
                .accessibilityIdentifier("settings-food-data-sources")
                #endif
                Toggle("Show Tips", isOn: showTips)
                    .accessibilityIdentifier("settings-show-tips")
                Button("Show Welcome and Tips Again") {
                    onboarding?.showWelcomeAndTipsAgain()
                }
                .accessibilityIdentifier("settings-show-welcome")
            } footer: {
                MedicalDisclaimer()
                    .accessibilityIdentifier("settings-disclaimer")
            }
        }
    }

    /// Screen tips on this device: off turns every tip off, on turns them
    /// back on without showing again the ones already closed. Device-local
    /// onboarding state, so not undoable, like Show Welcome and Tips Again.
    private var showTips: Binding<Bool> {
        Binding(
            get: { onboarding?.tipsOn ?? false },
            set: { isOn in
                if isOn {
                    onboarding?.turnOnTips()
                } else {
                    onboarding?.turnOffTips()
                }
            }
        )
    }
}
