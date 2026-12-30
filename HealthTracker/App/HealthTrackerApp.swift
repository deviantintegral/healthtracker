import HealthIntents
import SwiftData
import SwiftUI
import TipKit
#if os(iOS)
import UserNotifications
#endif

@main
struct HealthTrackerApp: App {
    static let mainWindowID = "main"

    /// One container shared by every window.
    private let container: ModelContainer
    /// Keeps Foods and logged foods in the on-device Spotlight index, for
    /// Siri. Siri's intents use the same container.
    private let spotlightIndexer: SpotlightIndexer
    /// The welcome and screen tips state, shared by every window.
    private let onboarding: Onboarding
    /// Settings > Backup & Restore > iCloud Sync, shared by every window.
    private let iCloudSync: ICloudSyncMonitor
    /// Syncs the unit preferences through iCloud. iCloud builds only.
    private let preferenceMirror: PreferenceMirror?
    /// Keeps the Calories widget current. `nil` where it can't be reached.
    private let widgetUpdater: WidgetUpdater?

    #if os(macOS)
    /// The Settings window's selected tab, shared with the main windows.
    @State private var settingsSelection = SettingsSelection()
    #endif

    #if os(iOS)
    /// Health sync, shared by every window. iPhone and iPad only: the Mac
    /// has no Health store and doesn't link HealthSync.
    private let healthSync: HealthSyncCoordinator
    /// Logging reminders, shared by every window. iPhone and iPad only.
    private let reminders: ReminderScheduler
    /// Tapped reminders waiting for a window to open their form.
    private let reminderRouter: ReminderRouter
    /// The notification center keeps only a weak reference to its
    /// delegate, so the app holds it.
    private let notificationDelegate: ReminderNotificationDelegate
    /// The Apple Watch app's link to this store. iPhone only: `nil` on iPad.
    private let watchLink: WatchLink?
    @Environment(\.scenePhase) private var scenePhase
    #endif

    init() {
        let isUITesting = ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument)
        if isUITesting {
            PreferenceKey.resetForUITesting()
            // A running UI test can switch the forced colour scheme.
            UITestAppearance.shared.startObserving()
            #if os(iOS)
            // `-ui-animations NO` (#288). On CI's iPhone simulators, a toolbar
            // menu, Edit mode or a sheet dismissing on Foods soon after it
            // appears left one of UIKit's in-process animations waiting for
            // frames that never came. UIKit then reported the app as
            // animating, so XCTest waited its full 60 s before each next
            // step until another transition restarted it. With UIKit's
            // animations off, that menu tap stalled in 0 of 10 launches on
            // CI, against 13 of 20 with them on (diagnostic run
            // 48783271022). UIKit changes then land at once, so screenshots
            // still show each settled state; SwiftUI's own animations run
            // as before.
            if UITestSeed.turnsOffUIKitAnimations {
                UIView.setAnimationsEnabled(false)
            }
            #endif
        }
        let onboarding = Onboarding.make()
        self.onboarding = onboarding
        // Tips use TipKit's default datastore, which stays on the device. UI
        // tests configure it only when they ask for tips (`-show-tips YES`),
        // so no popover appears in any other test. Those launches get a new,
        // empty datastore each time, so every tip is new, and a tip the test
        // closes stays closed as it does for a user
        // (`showAllTipsForTesting()` would show it again, over whatever the
        // test opened next).
        if !isUITesting || Onboarding.showsTipsForTesting() {
            var options: [Tips.ConfigurationOption] = [.displayFrequency(.immediate)]
            if isUITesting {
                let store = FileManager.default.temporaryDirectory.appending(path: "ui-test-tips-\(UUID().uuidString)")
                try? FileManager.default.createDirectory(at: store, withIntermediateDirectories: true)
                options.append(.datastoreLocation(.url(store)))
            }
            do {
                try Tips.configure(options)
            } catch {
                // Tips are a nicety: if TipKit can't start (say its datastore
                // can't open), the app runs on without them.
            }
        }
        // iCloud key-value storage needs the iCloud entitlement, which only
        // iCloud builds have. UI tests never touch iCloud.
        preferenceMirror = AppStore.isCloudKitBuild && !isUITesting ? PreferenceMirror.startShared() : nil
        onboarding.preferenceMirror = preferenceMirror
        #if DEBUG && HEALTHTRACKER_CLOUDKIT
        AppStore.initializeCloudKitSchemaIfRequested()
        #endif
        // Before the container, whose setup can fail straight away, and after
        // the schema tool, which sets up a store of its own.
        iCloudSync = ICloudSyncMonitor.make()
        // On a first launch of an iCloud build, watches for another device's
        // data. Before the container, which starts the import.
        let iCloudArrival = ICloudArrival.make(for: onboarding.settings)
        let container = AppStore.makeContainer()
        UITestSeed.seedIfRequested(container)
        UITestSeed.seedTrendsIfRequested(container)
        UITestSeed.seedWeightGoalIfRequested(container)
        UITestSeed.seedPendingScansIfRequested(container)
        UITestSeed.seedOwnPeanutButterIfRequested(container)
        self.container = container
        AppStore.prepareForUITesting(container)
        // Runs label scans queued on this device in the background.
        PendingScanRunner.start(container: container)
        spotlightIndexer = SiriSetup.start(container: container)
        widgetUpdater = WidgetUpdater.make(container: container)
        widgetUpdater?.start()
        #if os(iOS)
        healthSync = HealthSyncCoordinator.make(container: container)
        // HealthKit wants observer queries set up early at launch to deliver
        // background updates. This never asks for permission.
        healthSync.start()
        reminders = ReminderScheduler.make(container: container)
        // Plans reminders already on. This never asks for permission.
        reminders.start()
        // Set before launch finishes, so a tap that launches the app is
        // delivered. UI tests can pass a tap with `-open-reminder`.
        let reminderRouter = ReminderRouter.make()
        self.reminderRouter = reminderRouter
        notificationDelegate = ReminderNotificationDelegate(router: reminderRouter)
        UNUserNotificationCenter.current().delegate = notificationDelegate
        watchLink = WatchLink.make(container: container)
        watchLink?.start()
        #endif
        // Last: the store is seeded, and Apple Health's state is known.
        iCloudArrival?.use(container, checkStarted: onboarding.settings.iCloudCheckStarted)
        #if os(iOS)
        onboarding.decideLaunch(watching: iCloudArrival) { [healthSync] in
            (healthSync.isAvailable, healthSync.isConnected)
        }
        #else
        onboarding.decideLaunch(watching: iCloudArrival) { (available: false, connected: false) }
        #endif
    }

    var body: some Scene {
        WindowGroup(id: Self.mainWindowID) {
            RootView()
                .uiTestColorScheme()
                .environment(onboarding)
                .environment(iCloudSync)
                #if os(iOS)
                .environment(healthSync)
                .environment(reminders)
                .environment(reminderRouter)
                #else
                .environment(settingsSelection)
                #endif
        }
        .modelContainer(container)
        // A file opened from Finder or Files goes to an open main window
        // (RootView prefers every event), and opens one if none is open.
        .handlesExternalEvents(matching: ["*"])
        .commands {
            SidebarCommands()
            // View > Show/Hide Inspector (⌃⌘I) for the focused window.
            InspectorCommands()
            NewItemCommands()
            DataCommands()
            // Help > Show Welcome and Tips Again (no shortcut).
            WelcomeCommands()
            #if os(macOS)
            // File > Share Recipe… (a share menu, so no shortcut).
            ShareRecipeCommands()
            #endif
            SectionCommands()
            TrendRangeCommands()
            DayCommands()
            FoodCommands()
            MergeFoodsCommands()
            // File > Quick Look Photo (⌘Y).
            PhotoPreviewCommands()
            #if os(macOS)
            // On iPad, Copy, Cut and Paste are in the food and meal menus;
            // ⌘C, ⌘X and ⌘V stay with text editing.
            LogPasteboardCommands()
            #endif
            #if os(macOS)
            // File > Import from iPhone or iPad (Continuity Camera). The
            // Foods list and the scan sheet accept the photo.
            ImportFromDevicesCommands()
            // Help > What's New in HealthTracker.
            WhatsNewCommands()
            // Help > Food Data Sources.
            FoodDataSourcesCommands()
            // HealthTracker > About HealthTracker, with the commit hash in Debug builds.
            AboutCommands()
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 960, height: 640)
        .defaultLaunchBehavior(.presented)
        #endif
        #if os(iOS)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                onboarding.sceneDidBecomeActive()
                healthSync.sceneDidBecomeActive()
                reminders.sceneDidBecomeActive()
                watchLink?.sceneDidBecomeActive()
                widgetUpdater?.sceneDidBecomeActive()
                PendingScanRunner.shared?.sceneDidBecomeActive()
            } else if phase == .background {
                onboarding.sceneDidEnterBackground()
                widgetUpdater?.sceneDidEnterBackground()
                PendingScanRunner.shared?.sceneDidEnterBackground()
                // Inbox copies of opened files that no window holds.
                OpenedFiles.sweepInbox()
            }
        }
        #endif

        #if os(macOS)
        Settings {
            SettingsView()
                .environment(settingsSelection)
                .uiTestColorScheme()
                .environment(onboarding)
                .environment(iCloudSync)
        }
        .modelContainer(container)

        // Help > Food Data Sources opens this; it isn't listed in the Window
        // menu.
        Window("Food Data Sources", id: FoodDataSourcesCommands.windowID) {
            FoodDataSourcesWindow()
                .uiTestColorScheme()
        }
        .commandsRemoved()
        .defaultSize(width: 540, height: 640)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        // Help > What's New in HealthTracker opens this; it isn't listed in
        // the Window menu either.
        Window("What’s New", id: WhatsNewCommands.windowID) {
            WhatsNewWindow()
                .uiTestColorScheme()
        }
        .commandsRemoved()
        .defaultSize(width: 540, height: 640)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        #endif
    }
}
