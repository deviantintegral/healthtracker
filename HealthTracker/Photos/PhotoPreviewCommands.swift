import SwiftUI

/// What File > Quick Look Photo acts on in the focused window: the selected
/// food, recipe or scan's photos. The Foods list publishes it only while its
/// selection has a photo and no sheet is shown.
struct QuickLookPhotoAction {
    let open: () -> Void
}

extension FocusedValues {
    @Entry var quickLookPhoto: QuickLookPhotoAction?
}

/// File > Quick Look Photo (⌘Y), as in Finder. It opens the photo (or photos,
/// front first) of the item selected in Foods.
struct PhotoPreviewCommands: Commands {
    @FocusedValue(\.quickLookPhoto) private var quickLookPhoto

    var body: some Commands {
        CommandGroup(after: .saveItem) {
            Button("Quick Look Photo") { quickLookPhoto?.open() }
                .keyboardShortcut("y", modifiers: .command)
                .disabled(quickLookPhoto == nil)
                .accessibilityIdentifier("menu-quick-look-photo")
        }
    }
}
