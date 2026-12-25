import HealthStore
import SwiftData
import SwiftUI

/// The window's root: a tab bar (sidebar on iPad) on iOS, a sidebar split
/// view on macOS. Each window restores its own section and layout.
struct RootView: View {
    @SceneStorage(RootView.selectionKey) private var selection: AppSection = RootView.launchSection

    /// The window's Show/Hide Inspector choice. New windows show it; each
    /// section adds the column (`sectionInspector`) where there's room.
    @SceneStorage("inspectorShown") private var savedInspectorShown = true
    /// `savedInspectorShown`, mirrored in state for the sections' binding.
    /// The sections never get the `@SceneStorage` binding itself: SwiftUI
    /// reported it changed on every update, with the same value, while
    /// the window's traits were updating. On iPhone, Show Photos from a
    /// context menu starts such updates, and each one re-rendered Foods,
    /// whose list update changed the traits again: a loop that kept the
    /// main thread busy (CI's "main thread busy" in BarcodeTests). A
    /// state binding changes only with its value.
    @State private var inspectorShown = true

    #if os(macOS)
    @SceneStorage("sidebarHidden") private var sidebarHidden = false
    #else
    @State private var settingsShown = false
    /// Tapped reminders, shared by every window.
    @Environment(ReminderRouter.self) private var reminderRouter
    /// The window's size classes, which decide whether sections have room
    /// for the inspector (`inspectorAvailable`).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #endif

    /// The forms open as sheets in this window. Until they close, menu
    /// commands that would replace one are disabled (issue #436), and a
    /// tapped reminder, an opened file and the welcome wait.
    @State private var openForms = OpenForms()

    /// Set by File menu commands. The section that owns the item shows its
    /// form and clears the request.
    @State private var newItem: NewItem?
    /// Set by File menu backup commands; `backupFlow` runs them here.
    @State private var dataAction: DataAction?
    /// A backup opened from Finder or Files; `backupFlow` shows its
    /// restore confirmation in this window.
    @State private var openedBackup: URL?
    /// A recipe file opened from Finder or Files; Foods shows its import
    /// review and clears it.
    @State private var openedRecipe: URL?
    /// An opened recipe file waiting for this window's form to close:
    /// showing Foods would close the form with its section.
    @State private var waitingRecipe: URL?
    @Environment(\.modelContext) private var modelContext
    /// Pending scans, for the Foods badge. They change only when a scan is
    /// queued, read, dismissed or synced.
    @Query(PendingScan.newestFirst) private var pendingScans: [PendingScan]
    /// A name Siri asked to open New Food with. Foods shows the form and
    /// clears it.
    @State private var newFoodName: String?
    /// The device's onboarding state. Optional, so previews and tests
    /// without one don't crash.
    @Environment(Onboarding.self) private var onboarding: Onboarding?
    /// Whether this window shows the welcome, and its Show Tips toggle. The
    /// toggle lives here so `onDismiss` can record it.
    @State private var welcomeShown = false
    @State private var welcomeShowTips = true
    /// Whether this window shows What's New after an update.
    @State private var whatsNewShown = false

    #if os(macOS)
    @Environment(\.appearsActive) private var isFrontmost
    #else
    @Environment(\.scenePhase) private var scenePhase
    private var isFrontmost: Bool { scenePhase == .active }
    #endif

    var body: some View {
        contentWithCommands
            // Files opened from Finder or Files. With `handlesExternalEvents`,
            // one window gets each file: an open one if there is one.
            .onOpenURL(perform: route)
            .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
            .task { await openUITestFile() }
            .onChange(of: savedInspectorShown, initial: true) { _, shown in
                inspectorShown = shown
            }
            .onChange(of: inspectorShown) { _, shown in
                savedInspectorShown = shown
            }
            .onChange(of: newItem) { _, item in
                if let item { selection = item.section }
            }
            #if os(iOS)
            // A tapped reminder opens its form in the active window: iOS
            // brings that window forward for the tap. `take()` clears the
            // request, so other windows don't open it too.
            .onAppear(perform: openTappedReminder)
            .onChange(of: scenePhase) {
                if scenePhase == .background { reminderRouter.didEnterBackground() }
                openTappedReminder()
            }
            .onChange(of: reminderRouter.pending) { openTappedReminder() }
            .onChange(of: reminderRouter.openSettingsSheets) { openTappedReminder() }
            .onChange(of: showsForm) { openTappedReminder() }
            #endif
            .onChange(of: showsForm) { showWaitingRecipe() }
            // Siri's "add it" after a food wasn't found: the frontmost
            // window shows New Food with the name filled in.
            .onAppear(perform: claimSiriRequest)
            .onChange(of: SiriRequests.shared.pendingNewFoodName) { claimSiriRequest() }
            .onChange(of: isFrontmost) { claimSiriRequest() }
            // The welcome opens in one window, once nothing else is waiting
            // to present. Any way of closing it records that it was seen,
            // except while it still checks iCloud.
            .sheet(isPresented: $welcomeShown, onDismiss: {
                onboarding?.finishWelcome(showTips: welcomeShowTips)
            }, content: {
                WelcomeSheet(showTips: $welcomeShowTips)
                    .uiTestColorScheme()
                    .countsAsOpenForm()
            })
            // What's New after an update opens the same way. The welcome may
            // have been asked for meanwhile (Help).
            .sheet(isPresented: $whatsNewShown, onDismiss: {
                onboarding?.finishWhatsNew()
                claimWelcome()
            }, content: {
                WhatsNewSheet(releases: onboarding?.whatsNew ?? [])
                    .uiTestColorScheme()
                    .countsAsOpenForm()
            })
            // Not on an opened file or Siri request being taken: that is
            // when its own sheet presents.
            .onAppear(perform: claimWelcome)
            .onChange(of: onboarding?.welcomeRequested) { claimWelcome() }
            .onChange(of: onboarding?.launch) { welcomeDidMoveOn() }
            .onChange(of: isFrontmost) { claimWelcome() }
            .onChange(of: showsForm) { claimWelcome() }
            #if os(iOS)
            .onChange(of: settingsShown) { claimWelcome() }
            .onChange(of: reminderRouter.pending) { claimWelcome() }
            .onChange(of: reminderRouter.openSettingsSheets) { claimWelcome() }
            #endif
            // Last, so the sheets above count too.
            .environment(openForms)
    }

    private var showsForm: Bool { openForms.count > 0 }

    /// The sections, with what menu commands reach in this window. Apart
    /// from `body`, which is too long to type-check with these.
    private var contentWithCommands: some View {
        content
            // Withheld while a form is open, which each would replace.
            .focusedSceneValue(\.selectedSection, showsForm ? nil : $selection)
            .focusedSceneValue(\.newItem, showsForm ? nil : $newItem)
            .focusedSceneValue(\.dataAction, showsForm ? nil : $dataAction)
            .focusedSceneValue(\.showsForm, showsForm)
            // An opened backup waits for an open form: its confirmation
            // can't present over it on iPhone and iPad, and would replace
            // it on the Mac.
            .backupFlow(request: $dataAction, openedFile: $openedBackup, canPresentOpenedFile: !showsForm)
    }

    /// Routes a file opened from outside the app to what handles it here.
    /// Other URLs are ignored.
    private func route(_ url: URL) {
        switch OpenedFile(url: url) {
        case .backup(let url): openedBackup = url
        case .recipe(let url):
            // Held from now, so the iOS Inbox sweep can't delete it while it
            // waits; a file it replaces before Foods took it is let go.
            if let waiting = waitingRecipe ?? openedRecipe, waiting != url { OpenedFiles.release(waiting) }
            OpenedFiles.retain(url)
            openedRecipe = nil
            waitingRecipe = url
            showWaitingRecipe()
        case nil: break
        }
    }

    /// Hands an opened recipe file to Foods once no form is open here.
    private func showWaitingRecipe() {
        guard !showsForm, let url = waitingRecipe else { return }
        waitingRecipe = nil
        selection = .foods
        openedRecipe = url
    }

    /// `-open-backup` under UI testing: opens a file at launch through the
    /// same handler as `onOpenURL`.
    private func openUITestFile() async {
        if let url = await OpenedFiles.claimUITestFile(container: modelContext.container) {
            route(url)
        }
    }

    /// How many scans in To Review need the user (`PendingScanStatus`),
    /// shown as the badge on Foods. Read once per body, not per tab.
    private var foodsBadge: Int {
        pendingScans.count { PendingScanStatus($0).isAttention }
    }

    private func claimSiriRequest() {
        guard isFrontmost, SiriRequests.shared.pendingNewFoodName != nil,
              let name = SiriRequests.shared.claimNewFood()
        else { return }
        selection = .foods
        newFoodName = name
    }

    /// Shows the welcome, or else What's New after an update, in this window
    /// if it was requested and nothing else
    /// is waiting to present here: it is frontmost, and no open form, menu request,
    /// opened backup or recipe, Siri New Food or (on iOS) tapped reminder or Settings sheet
    /// is. `Onboarding` hands each request to one window only.
    private func claimWelcome() {
        guard let onboarding, onboarding.welcomeRequested || !onboarding.whatsNew.isEmpty,
              !welcomeShown, !whatsNewShown, isFrontmost,
              !showsForm, newItem == nil,
              openedBackup == nil, openedRecipe == nil, waitingRecipe == nil, SiriRequests.shared.pendingNewFoodName == nil
        else { return }
        #if os(iOS)
        guard !settingsShown, reminderRouter.pending == nil, reminderRouter.openSettingsSheets == 0
        else { return }
        #endif
        if onboarding.claimWelcome() {
            welcomeShowTips = onboarding.tipsOn
            welcomeShown = true
        } else if onboarding.claimWhatsNew() {
            whatsNewShown = true
        }
    }

    /// The open welcome's iCloud check ended: with nothing to show, the
    /// sheet closes. Otherwise a page took the check's place, and its Show
    /// Tips starts from the setting now (Settings can change it meanwhile).
    private func welcomeDidMoveOn() {
        guard welcomeShown, let onboarding else { return }
        if onboarding.launch == .none {
            welcomeShown = false
        } else {
            welcomeShowTips = onboarding.tipsOn
        }
    }

    #if os(iOS)
    private func openTappedReminder() {
        // An open Settings sheet closes itself for the tap first: the
        // section can't present its form over it. Any other form open in
        // this window stays, and the tap waits until the user closes it
        // (issue #310).
        guard scenePhase == .active, reminderRouter.pending != nil, reminderRouter.openSettingsSheets == 0,
              !showsForm, let reminder = reminderRouter.take()
        else { return }
        newItem = reminder.newItem
    }
    #endif

    #if os(macOS)
    private var content: some View {
        let badge = foodsBadge
        return NavigationSplitView(columnVisibility: columnVisibility) {
            List(AppSection.allCases, selection: sidebarSelection) { section in
                Label(section.title, systemImage: section.systemImage)
                    // None at zero.
                    .badge(section == .foods ? badge : 0)
                    .tag(section)
                    .accessibilityIdentifier(section.accessibilityIdentifier)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            NavigationStack {
                SectionView(section: selection, newItem: $newItem, newFoodName: $newFoodName, openedRecipe: $openedRecipe, inspectorShown: $inspectorShown)
            }
        }
        // Show Inspector, once per window, here rather than in each section
        // (as on iPad): a section's own button moved about the toolbar as
        // sections changed. It's shown only while the inspector is hidden.
        // macOS 27 puts it first in the section's group of buttons (a
        // `ToolbarSpacer` before or after it made no difference), and
        // Foods' search field stays at the trailing end: the layout the
        // user accepted on #167, since standard API can't move either.
        // While the inspector is open, Hide Inspector is in the column's
        // own toolbar, above the column (`SectionInspectorModifier`), so
        // only one button exists.
        .toolbar {
            if !inspectorShown {
                ToolbarItem {
                    Button {
                        inspectorShown = true
                    } label: {
                        Label("Show Inspector", systemImage: "sidebar.trailing")
                    }
                    .help("Show Inspector")
                    .accessibilityIdentifier("toggle-inspector")
                }
            }
        }
        .frame(minWidth: 700, minHeight: 450)
    }

    private var sidebarSelection: Binding<AppSection?> {
        Binding(get: { selection }, set: { if let section = $0 { selection = section } })
    }

    private var columnVisibility: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { sidebarHidden ? .detailOnly : .automatic },
            set: { sidebarHidden = $0 == .detailOnly }
        )
    }
    #else
    private var content: some View {
        let badge = foodsBadge
        return TabView(selection: $selection) {
            ForEach(AppSection.allCases) { section in
                Tab(section.title, systemImage: section.systemImage, value: section) {
                    NavigationStack {
                        SectionView(section: section, newItem: $newItem, newFoodName: $newFoodName, openedRecipe: $openedRecipe, inspectorShown: $inspectorShown)
                            // Today only, to keep the other tabs' toolbars
                            // clear. Leading, as Today's + is trailing.
                            .toolbar {
                                if section == .today {
                                    ToolbarItem(placement: .topBarLeading) {
                                        Button("Settings", systemImage: "gearshape") {
                                            settingsShown = true
                                        }
                                        .accessibilityIdentifier("open-settings")
                                    }
                                }
                            }
                    }
                }
                // None at zero.
                .badge(section == .foods ? badge : 0)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        // Settings, from Today's button. The goal links present their own.
        .sheet(isPresented: $settingsShown) {
            SettingsView()
                .uiTestColorScheme()
                .countsAsOpenForm()
        }
        // From the window, not each tab: a tab's own size class changes
        // with its inspector column (see `inspectorAvailable`).
        .environment(
            \.inspectorAvailable,
            InspectorLayout.isAvailable(horizontal: horizontalSizeClass, vertical: verticalSizeClass)
        )
    }
    #endif
}

extension RootView {
    /// Launch argument that, with `AppStore.uiTestingArgument`, chooses the
    /// section a window starts on, for example `-start-section foods`.
    static let startSectionArgument = "-start-section"

    /// Where the window's section is saved. Under UI testing each launch
    /// gets its own key, so no window restores the section an earlier test
    /// left: iOS restored it on some launches only, which made tests
    /// depend on the order they ran in.
    static let selectionKey: String = ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument)
        ? "selectedSection-\(UUID().uuidString)"
        : "selectedSection"

    /// The section a new window starts on: Today, or under UI testing the
    /// one `-start-section` names.
    static let launchSection: AppSection = {
        guard ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument),
              let name = UserDefaults.standard.string(forKey: String(startSectionArgument.dropFirst())),
              let section = AppSection(rawValue: name)
        else { return .today }
        return section
    }()
}

#Preview {
    RootView()
        .modelContainer(AppStore.makeContainer(.inMemory))
        #if os(iOS)
        .environment(ReminderRouter())
        #endif
}
