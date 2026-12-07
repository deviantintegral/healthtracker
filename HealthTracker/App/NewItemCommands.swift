import HealthCore
import SwiftUI

/// Something the File menu (or, on iOS, a tapped reminder) can create in
/// the focused window.
enum NewItem: Hashable, Identifiable {
    case meal
    case food
    /// A food scanned from photos (File > New Food from Photos…).
    case foodFromPhotos
    /// A food found by its barcode: File > New Food from Barcode Photo… on
    /// the Mac, Scan Barcode on iPad.
    case foodFromBarcode
    case recipe
    /// A recipe imported from a link or photos (File > Import Recipe…).
    case importRecipe
    /// A recipe shared as a `.htrecipe` file (File > Import Recipe File…).
    case importRecipeFile
    case weight
    /// Add Food for today's meal of this type, or for a new meal of this
    /// type when there's none yet. Requested by a meal reminder.
    case addFood(MealType)

    var id: Self { self }

    /// The section that shows the new item.
    var section: AppSection {
        switch self {
        case .meal, .addFood: .log
        case .food, .foodFromPhotos, .foodFromBarcode, .recipe, .importRecipe, .importRecipeFile: .foods
        case .weight: .weight
        }
    }
}

extension View {
    /// Runs `action` when the File menu requests `item`, then clears the
    /// request. Also runs on appear, because choosing the command can switch
    /// to this section in the same update.
    func onNewItem(_ item: NewItem, request: Binding<NewItem?>, perform action: @escaping () -> Void) -> some View {
        task(id: request.wrappedValue) {
            guard request.wrappedValue == item else { return }
            request.wrappedValue = nil
            action()
        }
    }
}

extension FocusedValues {
    /// Set by the focused window; a command sets it to open that item's form.
    @Entry var newItem: Binding<NewItem?>?
}

/// File menu: New Meal takes ⌘N as the primary action (as New Message does
/// in Mail), so New Window moves to ⌥⌘N. New Recipe takes ⇧⌘N, and Import
/// Recipe… ⌥⇧⌘N. Import Recipe File… takes ⌘O, as Open does elsewhere,
/// since the app has no documents to open. New Food from Photos takes ⇧⌘O
/// and its barcode variant ⌥⌘O.
struct NewItemCommands: Commands {
    @FocusedValue(\.newItem) private var newItem
    @Environment(\.openWindow) private var openWindow

    /// The Mac reads the barcode from a photo; iPad scans it with the camera.
    private static var barcodeTitle: LocalizedStringKey {
        #if os(macOS)
        "New Food from Barcode Photo…"
        #else
        "Scan Barcode…"
        #endif
    }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Meal") { newItem?.wrappedValue = .meal }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(newItem == nil)
            Button("New Food") { newItem?.wrappedValue = .food }
                .disabled(newItem == nil)
            Button("New Food from Photos…") { newItem?.wrappedValue = .foodFromPhotos }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .disabled(newItem == nil)
            Button(Self.barcodeTitle) { newItem?.wrappedValue = .foodFromBarcode }
                .keyboardShortcut("o", modifiers: [.command, .option])
                .disabled(newItem == nil)
            Button("New Recipe") { newItem?.wrappedValue = .recipe }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(newItem == nil)
            Button("Import Recipe…") { newItem?.wrappedValue = .importRecipe }
                .keyboardShortcut("n", modifiers: [.command, .shift, .option])
                .disabled(newItem == nil)
            Button("Import Recipe File…") { newItem?.wrappedValue = .importRecipeFile }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(newItem == nil)
            Button("New Weight Entry") { newItem?.wrappedValue = .weight }
                .disabled(newItem == nil)
            Divider()
            Button("New Window") { openWindow(id: HealthTrackerApp.mainWindowID) }
                .keyboardShortcut("n", modifiers: [.command, .option])
        }
    }
}
