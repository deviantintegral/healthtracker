import SwiftUI

// The shared inspector: a right-hand column on the Mac and on iPad in
// regular width, owned by each section.
//
// Adding a section's inspector (the extension point for the Today, Trends,
// Foods and Weight inspectors):
//
// 1. In the section's view, take `inspectorShown` from `SectionView` as a
//    binding, and apply `sectionInspector(isPresented:content:)` to the
//    section's content (inside its `NavigationStack`, where the section's
//    selection is in scope). Apply it before the view's `.sheet`
//    modifiers: a sheet inside the inspector didn't present when File > New
//    asked for it on the Mac (Weight). It adds the column, plus a Show/Hide
//    Inspector toolbar button on iPad (the Mac's is in `RootView`, once per
//    window), and hides both where there's no room (iPhone, compact iPad).
//    Log, Weight and Trends apply it themselves; Today and Foods get theirs
//    in `SectionView` until their plans move it into the view.
// 2. Build the content from the shared parts, so every inspector looks the
//    same: `InspectorPane` for one selected item (a title, a summary line,
//    then `Section`s of `LabeledContent`), `InspectorMultipleSelection` for
//    several, and `InspectorEmptyState` for none.
// 3. Editable fields follow one save rule: no Save button. A picker or
//    stepper change commits at once; a text, number or date field commits
//    on submit or when focus leaves it (`commitsOnSubmitOrFocusChange`), and
//    only when its value is valid (show an error in the field otherwise).
//    Each commit is one `ModelContext.edit(undoManager:)` with a named undo
//    action. Pass the section's `undoManager` to the inspector: the
//    inspector column's own may not be the window's.
// 4. "Open for editing" actions (double-click, Return, Edit…) set
//    `inspectorShown = true` and move focus to the first field. Selecting
//    something never opens a hidden inspector. Where the inspector isn't
//    available (the `inspectorAvailable` environment value, never the
//    section's own size classes), those actions keep their
//    sheets.
//
// View > Show/Hide Inspector (⌃⌘I) comes from SwiftUI's `InspectorCommands`
// and toggles the focused window's inspector.

/// Where the inspector column is available.
enum InspectorLayout {
    /// The column's width, shared by every section.
    static let minWidth: CGFloat = 240
    static let idealWidth: CGFloat = 300

    /// Always on the Mac. On iOS, only when both size classes are regular:
    /// iPad full screen or in a wide Split View. iPhone (even a large one in
    /// landscape, which has a compact height) and compact iPad keep sheets.
    static func isAvailable(
        horizontal: UserInterfaceSizeClass?,
        vertical: UserInterfaceSizeClass?
    ) -> Bool {
        #if os(macOS)
        true
        #else
        horizontal == .regular && vertical == .regular
        #endif
    }
}

extension EnvironmentValues {
    /// Whether the window has room for the inspector column
    /// (`InspectorLayout.isAvailable`). `RootView` sets it from the
    /// window's size classes. Sections read this rather than their own size
    /// classes: inside a section, the inspector column narrows the content,
    /// which can turn its size class compact, hide the column, widen the
    /// content again, and loop (an iPad hang).
    @Entry var inspectorAvailable: Bool = {
        #if os(macOS)
        true
        #else
        false
        #endif
    }()
}

extension View {
    /// Adds the section's inspector column and, on iPad, its Show/Hide
    /// Inspector toolbar button. `isPresented` is the window's choice
    /// (`RootView`'s scene storage); where the inspector isn't available,
    /// neither the column nor the button is shown, and the choice is kept.
    func sectionInspector<Content: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(SectionInspectorModifier(isPresented: isPresented, inspector: content))
    }
}

private struct SectionInspectorModifier<Inspector: View>: ViewModifier {
    @Binding var isPresented: Bool
    let inspector: () -> Inspector

    @Environment(\.inspectorAvailable) private var isAvailable

    func body(content: Content) -> some View {
        content
            // A fixed minimum for the section. The inspector is a split
            // view inside the window's own, and a section whose minimum
            // width depends on its width (Trends' adaptive grid: two
            // columns need more room than one) made the two split views
            // resize each other until AppKit threw ("more Update
            // Constraints in Window passes than there are views").
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .inspector(isPresented: shown) {
                inspector()
                    .inspectorColumnWidth(min: InspectorLayout.minWidth, ideal: InspectorLayout.idealWidth)
            }
            #if os(iOS)
            // SwiftUI's inspector picks a column or a sheet from the size
            // class where it's applied, and its column can narrow that view
            // to compact: column, sheet, column, a layout loop that hung the
            // iPad on returning to a tab. Where the window has room, it gets
            // the window's regular width. Set without reading the size
            // class, so this body doesn't depend on it.
            .transformEnvironment(\.horizontalSizeClass) { sizeClass in
                if isAvailable { sizeClass = .regular }
            }
            .toolbar {
                if isAvailable {
                    ToolbarItem {
                        Button {
                            isPresented.toggle()
                        } label: {
                            Label(isPresented ? "Hide Inspector" : "Show Inspector", systemImage: "sidebar.trailing")
                        }
                        .help(isPresented ? "Hide Inspector" : "Show Inspector")
                        .accessibilityIdentifier("toggle-inspector")
                    }
                }
            }
            #endif
    }

    /// The inspector's binding where it's unavailable. It stays false, and
    /// writes to it never reach the window's choice.
    @State private var hidden = false

    /// Shown only where available. Elsewhere (a compact iPad, which would
    /// show it as a sheet), changes are ignored, so the window's choice
    /// returns when it's wide again.
    ///
    /// Both are stored bindings, never `Binding(get:set:)`. SwiftUI
    /// publishes this binding as a focused value (for Show/Hide Inspector),
    /// and a computed binding is a new value on every update, so the
    /// window's focused values never settled: each update re-rendered the
    /// window, whose TabView reset its tabs and updated every tab again.
    /// On iPad that could hang the app when switching tabs.
    private var shown: Binding<Bool> {
        isAvailable ? $isPresented : $hidden
    }
}

extension View {
    /// The inspectors' save rule for text, number and date fields: `commit`
    /// runs when the field is submitted, when focus moves (`focus` is the
    /// inspector's `@FocusState` value), and when the editor goes away (the
    /// selection changed or the inspector was hidden). `commit` must check
    /// the value is valid and changed, so extra calls do nothing.
    func commitsOnSubmitOrFocusChange<Focus: Hashable>(_ focus: Focus, perform commit: @escaping () -> Void) -> some View {
        onSubmit(commit)
            .onChange(of: focus) { commit() }
            .onDisappear(perform: commit)
    }

    /// Moves focus to an inspector field when an "open for editing" action
    /// asks for `field` through `request`, then clears the request. `focus`
    /// sets the editor's `@FocusState`.
    func focusesOnRequest<Field: Hashable>(
        _ request: Binding<Field?>,
        for field: Field,
        focus: @escaping () -> Void
    ) -> some View {
        task(id: request.wrappedValue) {
            guard request.wrappedValue == field else { return }
            // Focus set at once is lost: the column may still be sliding
            // in, and on the Mac the list keeps keyboard focus until the
            // double-click that asked has finished.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            focus()
            request.wrappedValue = nil
        }
    }
}
