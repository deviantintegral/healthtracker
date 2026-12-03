import SwiftData
import SwiftUI

extension View {
    /// All windows share the main model context. Whichever window is active
    /// lends the context its undo manager, so Edit > Undo (⌘Z, or shake to
    /// undo on iOS) reverts SwiftData changes made in that window.
    func adoptsUndoManagerForModelContext() -> some View {
        modifier(UndoManagerAdoption())
    }
}

private struct UndoManagerAdoption: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    #if os(macOS)
    @Environment(\.appearsActive) private var appearsActive
    #else
    @Environment(\.scenePhase) private var scenePhase
    #endif

    func body(content: Content) -> some View {
        content
            .onAppear(perform: adopt)
            #if os(macOS)
            .onChange(of: appearsActive) { _, active in
                if active { adopt() }
            }
            #else
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { adopt() }
            }
            #endif
    }

    private func adopt() {
        if let undoManager {
            modelContext.undoManager = undoManager
        }
    }
}
