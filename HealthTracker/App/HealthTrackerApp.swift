import SwiftData
import SwiftUI

@main
struct HealthTrackerApp: App {
    /// One container shared by every window.
    private let container = AppStore.makeContainer()

    init() {
        if ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument) {
            PreferenceKey.resetForUITesting()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
        .commands {
            SidebarCommands()
            SectionCommands()
            DayCommands()
        }
        #if os(macOS)
        .defaultSize(width: 960, height: 640)
        #endif

        #if os(macOS)
        Settings {
            SettingsView()
        }
        .modelContainer(container)
        #endif
    }
}
