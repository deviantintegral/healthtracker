import SwiftData
import SwiftUI

/// The window's root: a tab bar (sidebar on iPad) on iOS, a sidebar split
/// view on macOS. Each window restores its own section and layout.
struct RootView: View {
    @SceneStorage("selectedSection") private var selection: AppSection = .today

    #if os(macOS)
    @SceneStorage("sidebarHidden") private var sidebarHidden = false
    @SceneStorage("inspectorShown") private var inspectorShown = false
    #else
    @State private var settingsShown = false
    /// A tapped reminder's form, held while Settings closes: the section
    /// can't present its sheet over Settings.
    @State private var itemAfterSettings: NewItem?
    /// Tapped reminders, shared by every window.
    @Environment(ReminderRouter.self) private var reminderRouter
    @Environment(\.scenePhase) private var scenePhase
    #endif

    /// Set by File menu commands. The section that owns the item shows its
    /// form and clears the request.
    @State private var newItem: NewItem?
    /// Set by File menu backup commands; `backupFlow` runs them here.
    @State private var dataAction: DataAction?

    var body: some View {
        content
            .focusedSceneValue(\.selectedSection, $selection)
            .focusedSceneValue(\.newItem, $newItem)
            .focusedSceneValue(\.dataAction, $dataAction)
            .backupFlow(request: $dataAction)
            .onChange(of: newItem) { _, item in
                if let item { selection = item.section }
            }
            #if os(iOS)
            // A tapped reminder opens its form in the active window: iOS
            // brings that window forward for the tap. `take()` clears the
            // request, so other windows don't open it too.
            .onAppear(perform: openTappedReminder)
            .onChange(of: scenePhase) { openTappedReminder() }
            .onChange(of: reminderRouter.pending) { openTappedReminder() }
            #endif
    }

    #if os(iOS)
    private func openTappedReminder() {
        guard scenePhase == .active, reminderRouter.pending != nil,
              let reminder = reminderRouter.take()
        else { return }
        if settingsShown {
            itemAfterSettings = reminder.newItem
            settingsShown = false
        } else {
            newItem = reminder.newItem
        }
    }

    /// Settings closed: open the form a reminder tap asked for meanwhile.
    private func settingsDismissed() {
        if let item = itemAfterSettings {
            itemAfterSettings = nil
            newItem = item
        }
    }
    #endif

    #if os(macOS)
    private var content: some View {
        NavigationSplitView(columnVisibility: columnVisibility) {
            List(AppSection.allCases, selection: sidebarSelection) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
                    .accessibilityIdentifier(section.accessibilityIdentifier)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            NavigationStack {
                SectionView(section: selection, newItem: $newItem)
            }
        }
        .inspector(isPresented: $inspectorShown) {
            ContentUnavailableView("No Selection", systemImage: "sidebar.trailing")
                .inspectorColumnWidth(min: 220, ideal: 260)
        }
        .toolbar {
            ToolbarItem {
                Button {
                    inspectorShown.toggle()
                } label: {
                    Label(inspectorShown ? "Hide Inspector" : "Show Inspector", systemImage: "sidebar.trailing")
                }
                .help(inspectorShown ? "Hide Inspector" : "Show Inspector")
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
        TabView(selection: $selection) {
            ForEach(AppSection.allCases) { section in
                Tab(section.title, systemImage: section.systemImage, value: section) {
                    NavigationStack {
                        SectionView(section: section, newItem: $newItem)
                            .toolbar {
                                if section == .today {
                                    ToolbarItem {
                                        Button("Settings", systemImage: "gearshape") {
                                            settingsShown = true
                                        }
                                        .accessibilityIdentifier("open-settings")
                                        .sheet(isPresented: $settingsShown, onDismiss: settingsDismissed) {
                                            SettingsView()
                                                .preferredColorScheme(UITestSeed.colorScheme)
                                        }
                                    }
                                }
                            }
                    }
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
    }
    #endif
}

#Preview {
    RootView()
        .modelContainer(AppStore.makeContainer(.inMemory))
        #if os(iOS)
        .environment(ReminderRouter())
        #endif
}
