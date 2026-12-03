import SwiftData
import SwiftUI

/// The window's root: a tab bar (sidebar on iPad) on iOS, a sidebar split
/// view on macOS. Each window restores its own section and layout.
struct RootView: View {
    @SceneStorage("selectedSection") private var selection: AppSection = .today

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    #if os(macOS)
    @SceneStorage("sidebarHidden") private var sidebarHidden = false
    @SceneStorage("inspectorShown") private var inspectorShown = false
    @Environment(\.appearsActive) private var appearsActive
    #else
    @Environment(\.scenePhase) private var scenePhase
    #endif

    var body: some View {
        content
            .onAppear(perform: adoptUndoManager)
            #if os(macOS)
            .onChange(of: appearsActive) { _, active in
                if active { adoptUndoManager() }
            }
            #else
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { adoptUndoManager() }
            }
            #endif
    }

    /// All windows share the main context. The active window lends it its
    /// undo manager, so Edit > Undo (and shake to undo on iOS) reverts
    /// SwiftData changes made in that window.
    private func adoptUndoManager() {
        if let undoManager {
            modelContext.undoManager = undoManager
        }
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
                    }
                }
                .accessibilityIdentifier(section.accessibilityIdentifier)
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
