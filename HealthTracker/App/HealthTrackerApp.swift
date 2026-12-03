import SwiftData
import SwiftUI

@main
struct HealthTrackerApp: App {
    static let mainWindowID = "main"

    /// One container shared by every window.
    private let container = AppStore.makeContainer()

    init() {
        if ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument) {
            PreferenceKey.resetForUITesting()
        }
    }

    var body: some Scene {
        WindowGroup(id: Self.mainWindowID) {
            RootView()
        }
        .modelContainer(container)
        .commands {
            SidebarCommands()
            NewItemCommands()
            SectionCommands()
            DayCommands()
        }
        #if os(macOS)
        .defaultSize(width: 960, height: 640)
        .defaultLaunchBehavior(.presented)
        #endif

        #if os(macOS)
        Settings {
            SettingsView()
        }
        .modelContainer(container)
        #endif
    }
}
