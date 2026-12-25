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
//    Inspector toolbar button, and hides both where there's no room
//    (iPhone, compact iPad). Every section applies it itself. Where the
//    button lives: on iPad it's pinned to the trailing edge of the
//    toolbar; on the Mac, while the column is open, it's in the column's
//    own toolbar, above it (as in Xcode), and while the column is hidden
//    `RootView` shows it in the window's toolbar, once per window. Only
//    one exists at a time.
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
//    something never opens a hidden inspector, except a food in Foods on
//    iPad, where a tap opens its details, as on iPhone. Where the inspector isn't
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
    /// Adds the section's inspector column and its Show/Hide Inspector
    /// toolbar button (on iPad, pinned to the trailing edge; on the Mac,
    /// above the open column, with `RootView` showing it while hidden).
    /// `isPresented` is the window's choice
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
        if isAvailable {
            withInspector(content)
        } else {
            // No `.inspector` at all where there's no room (iPhone, compact
            // iPad). Even never presented, it hosts the section's list in a
            // container the navigation bar can't follow: on iPhone the
            // large title collapsed on scrolling and didn't come back at
            // the top, leaving the list under the bar (issue #272).
            content
        }
    }

    private func withInspector(_ content: Content) -> some View {
        content
            // A fixed minimum for the section. The inspector is a split
            // view inside the window's own, and a section whose minimum
            // width depends on its width (Trends' adaptive grid: two
            // columns need more room than one) made the two split views
            // resize each other until AppKit threw ("more Update
            // Constraints in Window passes than there are views").
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            // The stored binding itself, never `Binding(get:set:)`. SwiftUI
            // publishes it as a focused value (for Show/Hide Inspector), and
            // a computed binding is a new value on every update, so the
            // window's focused values never settled: each update re-rendered
            // the window, whose TabView reset its tabs and updated every tab
            // again. On iPad that could hang the app when switching tabs.
            .inspectorColumn(isAvailable: true, isPresented: $isPresented) {
                inspector()
                    .inspectorColumnWidth(min: InspectorLayout.minWidth, ideal: InspectorLayout.idealWidth)
                    #if os(macOS)
                    // Only while the column is shown: the column's toolbar
                    // item stayed in the window's toolbar after the column
                    // hid, beside `RootView`'s Show Inspector button.
                    .toolbar {
                        if isPresented {
                            ToolbarItem {
                                Button {
                                    isPresented = false
                                } label: {
                                    Label("Hide Inspector", systemImage: "sidebar.trailing")
                                }
                                .help("Hide Inspector")
                                .accessibilityIdentifier("toggle-inspector")
                            }
                        }
                    }
                    #endif
            }
            #if os(iOS)
            // SwiftUI's inspector picks a column or a sheet from the size
            // class where it's applied, and its column can narrow that view
            // to compact: column, sheet, column, a layout loop that hung the
            // iPad on returning to a tab. Where the window has room, it gets
            // the window's regular width. Set without reading the size
            // class, so this body doesn't depend on it.
            .environment(\.horizontalSizeClass, .regular)
            .toolbar {
                ToolbarItem(placement: .topBarPinnedTrailing) {
                    Button {
                        isPresented.toggle()
                    } label: {
                        Label(isPresented ? "Hide Inspector" : "Show Inspector", systemImage: "sidebar.trailing")
                    }
                    .help(isPresented ? "Hide Inspector" : "Show Inspector")
                    .accessibilityIdentifier("toggle-inspector")
                }
            }
            #endif
    }
}

extension View {
    /// SwiftUI's `.inspector`, only where `isAvailable`; elsewhere the view
    /// is returned untouched. The app's only use of `.inspector`
    /// (`scripts/check-ui-patterns.sh` fails on any other).
    ///
    /// Even never presented, `.inspector` hosts the view in a container the
    /// navigation bar can't follow: on iPhone a list's or form's large title
    /// collapsed on scrolling and didn't come back at the top (issue #272,
    /// and Edit Food's form after it). So pass `false` wherever the column
    /// can't show (iPhone, compact iPad) or has nothing to show, and present
    /// the content some other way there (a sheet).
    @ViewBuilder
    func inspectorColumn<Content: View>(
        isAvailable: Bool,
        isPresented: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        if isAvailable {
            inspector(isPresented: isPresented, content: content)
        } else {
            self
        }
    }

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
