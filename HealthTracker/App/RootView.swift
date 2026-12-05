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
    #endif

    /// Set by File menu commands. The section that owns the item shows its
    /// form and clears the request.
    @State private var newItem: NewItem?
    /// Set by File menu backup commands; `backupFlow` runs them here.
    @State private var dataAction: DataAction?
    /// A name Siri asked to open New Food with. Foods shows the form and
    /// clears it.
    @State private var newFoodName: String?

    #if os(macOS)
    @Environment(\.appearsActive) private var isFrontmost
    #else
    @Environment(\.scenePhase) private var scenePhase
    private var isFrontmost: Bool { scenePhase == .active }
    #endif

    var body: some View {
        content
            .focusedSceneValue(\.selectedSection, $selection)
            .focusedSceneValue(\.newItem, $newItem)
            .focusedSceneValue(\.dataAction, $dataAction)
            .backupFlow(request: $dataAction)
            .onChange(of: newItem) { _, item in
                if let item { selection = item.section }
            }
            // Siri's "add it" after a food wasn't found: the frontmost
            // window shows New Food with the name filled in.
            .onAppear(perform: claimSiriRequest)
            .onChange(of: SiriRequests.shared.pendingNewFoodName) { claimSiriRequest() }
            .onChange(of: isFrontmost) { claimSiriRequest() }
    }

    private func claimSiriRequest() {
        guard isFrontmost, SiriRequests.shared.pendingNewFoodName != nil,
              let name = SiriRequests.shared.claimNewFood()
        else { return }
        selection = .foods
        newFoodName = name
    }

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
                SectionView(section: selection, newItem: $newItem, newFoodName: $newFoodName)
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
                        SectionView(section: section, newItem: $newItem, newFoodName: $newFoodName)
                            .toolbar {
                                if section == .today {
                                    ToolbarItem {
                                        Button("Settings", systemImage: "gearshape") {
                                            settingsShown = true
                                        }
                                        .accessibilityIdentifier("open-settings")
                                        .sheet(isPresented: $settingsShown) {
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
}
