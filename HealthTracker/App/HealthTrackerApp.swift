import SwiftData
import SwiftUI

@main
struct HealthTrackerApp: App {
    static let mainWindowID = "main"

    /// One container shared by every window.
    private let container: ModelContainer

    #if os(iOS)
    /// Health sync, shared by every window. iPhone and iPad only: the Mac
    /// has no Health store and doesn't link HealthSync.
    private let healthSync: HealthSyncCoordinator
    /// Logging reminders, shared by every window. iPhone and iPad only.
    private let reminders: ReminderScheduler
    @Environment(\.scenePhase) private var scenePhase
    #endif

    init() {
        if ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument) {
            PreferenceKey.resetForUITesting()
        }
        let container = AppStore.makeContainer()
        UITestSeed.seedIfRequested(container)
        UITestSeed.seedTrendsIfRequested(container)
        self.container = container
        AppStore.prepareForUITesting(container)
        #if os(iOS)
        healthSync = HealthSyncCoordinator.make(container: container)
        // HealthKit wants observer queries set up early at launch to deliver
        // background updates. This never asks for permission.
        healthSync.start()
        reminders = ReminderScheduler.make(container: container)
        // Plans reminders already on. This never asks for permission.
        reminders.start()
        #endif
    }

    var body: some Scene {
        WindowGroup(id: Self.mainWindowID) {
            RootView()
                .preferredColorScheme(UITestSeed.colorScheme)
                #if os(iOS)
                .environment(healthSync)
                .environment(reminders)
                #endif
        }
        .modelContainer(container)
        .commands {
            SidebarCommands()
            NewItemCommands()
            DataCommands()
            SectionCommands()
            TrendRangeCommands()
            DayCommands()
            FoodCommands()
            MergeFoodsCommands()
            #if os(macOS)
            // On iPad, Copy Meal and Paste Meal are in the meal menu and the
            // Log toolbar; ⌘C and ⌘V stay with text editing.
            MealPasteboardCommands()
            #endif
            #if os(macOS)
            // File > Import from iPhone or iPad (Continuity Camera). The
            // Foods list and the scan sheet accept the photo.
            ImportFromDevicesCommands()
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 960, height: 640)
        .defaultLaunchBehavior(.presented)
        #endif
        #if os(iOS)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                healthSync.sceneDidBecomeActive()
                reminders.sceneDidBecomeActive()
            }
        }
        #endif

        #if os(macOS)
        Settings {
            SettingsView()
                .preferredColorScheme(UITestSeed.colorScheme)
        }
        .modelContainer(container)
        #endif
    }
}
