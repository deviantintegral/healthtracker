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

    var body: some View {
        content
            .focusedSceneValue(\.selectedSection, $selection)
            .adoptsUndoManagerForModelContext()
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
                SectionPlaceholderView(section: selection)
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
                        SectionPlaceholderView(section: section)
                            .toolbar {
                                if section == .today {
                                    ToolbarItem {
                                        Button("Settings", systemImage: "gearshape") {
                                            settingsShown = true
                                        }
                                    }
                                }
                            }
                    }
                }
                .accessibilityIdentifier(section.accessibilityIdentifier)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .sheet(isPresented: $settingsShown) {
            SettingsView()
        }
    }
    #endif
}

#Preview {
    RootView()
        .modelContainer(AppStore.makeContainer(.inMemory))
}
