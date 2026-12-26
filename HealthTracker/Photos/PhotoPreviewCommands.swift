import SwiftUI

/// What File > Quick Look Photo acts on in the focused window: the selected
/// food, recipe or scan's photos. The Foods list publishes it only while its
/// selection has a photo.
///
/// It compares equal by `id` (the selected item), not by its closure, as
/// #194 did for the inspector's binding: a focused value that never
/// compares equal to the last one re-renders the window on every update,
/// which hung the iPad's Foods inspector.
struct QuickLookPhotoAction: Equatable {
    /// The selected item whose photos `open` shows.
    let id: AnyHashable
    let open: () -> Void

    static func == (lhs: QuickLookPhotoAction, rhs: QuickLookPhotoAction) -> Bool {
        lhs.id == rhs.id
    }
}

extension FocusedValues {
    @Entry var quickLookPhoto: QuickLookPhotoAction?
}

/// File > Quick Look Photo (⌘Y), as in Finder. It opens the photo (or photos,
/// front first) of the item selected in Foods.
struct PhotoPreviewCommands: Commands {
    @FocusedValue(\.quickLookPhoto) private var quickLookPhoto
    @FocusedValue(\.openForms) private var openForms

    var body: some Commands {
        CommandGroup(after: .saveItem) {
            Button("Quick Look Photo") { openForms.ifNoFormIsOpen { quickLookPhoto?.open() } }
                .keyboardShortcut("y", modifiers: .command)
                .disabled(quickLookPhoto == nil)
                .accessibilityIdentifier("menu-quick-look-photo")
        }
    }
}
