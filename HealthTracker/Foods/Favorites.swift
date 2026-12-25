import HealthStore
import SwiftData
import SwiftUI

/// Starring foods, shared by Foods, the Add Food picker, the Log and the
/// Food menu. With several foods, the action adds them all unless every one
/// is already a favourite.
enum Favorites {
    /// Whether the action for `foods` adds (rather than removes) favourites.
    static func adds(_ foods: [Food]) -> Bool {
        foods.contains { !$0.isFavorite }
    }

    /// "Add to Favourites" or "Remove from Favourites".
    static func title(for foods: [Food]) -> String {
        adds(foods) ? String(localized: "Add to Favourites") : String(localized: "Remove from Favourites")
    }

    static func systemImage(for foods: [Food]) -> String {
        adds(foods) ? "star" : "star.slash"
    }

    /// Adds or removes `foods` as one undoable change.
    @MainActor
    static func toggle(_ foods: [Food], in context: ModelContext, undoManager: UndoManager?) {
        guard !foods.isEmpty else { return }
        let isFavorite = adds(foods)
        context.edit(undoManager: undoManager) {
            for food in foods {
                food.isFavorite = isFavorite
            }
        }
        undoManager?.setActionName(String(localized: "Favourite"))
    }

    /// Whether the action for `foods` does what a context menu item titled
    /// for `titled` says. The item acts on those of `titled` still chosen
    /// (`SelectionMenuTarget`), and "Add to Favourites" must never remove a
    /// favourite.
    static func keepsTitle(_ foods: [Food], titledFor titled: [Food]) -> Bool {
        !foods.isEmpty && adds(foods) == adds(titled)
    }
}

/// A star button that favourites or unfavourites one food in place.
struct FavoriteButton: View {
    let food: Food

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        Button {
            Favorites.toggle([food], in: modelContext, undoManager: undoManager)
        } label: {
            Label(Favorites.title(for: [food]), systemImage: food.isFavorite ? "star.fill" : "star")
                .labelStyle(.iconOnly)
                // `Color.secondary`, not the `.secondary` shape style: inside a
                // borderless button the style is a lighter level of the
                // button's blue tint, which drew the unselected star pale blue.
                .foregroundStyle(food.isFavorite ? Color.yellow : Color.secondary)
                .minimumHitTarget()
        }
        .buttonStyle(.borderless)
        // Names the food, so VoiceOver doesn't read a list of identical
        // "Add to Favourites" buttons. The Food menu keeps its short title.
        .accessibilityLabel(food.isFavorite ? String(localized: "Remove \(food.name) from Favourites") : String(localized: "Add \(food.name) to Favourites"))
        .accessibilityIdentifier("entry-star-\(food.name)")
    }
}

/// The foods the Food menu's Add to / Remove from Favourites acts on in the
/// focused window: the Foods selection, or the foods of the Log selection.
struct FavoriteTarget {
    let foods: [Food]
    /// Toggles `foods` with the window's model context and undo manager.
    let toggle: () -> Void
}

extension View {
    /// Publishes `foods` (when not empty) for the Food menu's favourite
    /// command.
    func focusedFavoriteTarget(_ foods: [Food], context: ModelContext, undoManager: UndoManager?) -> some View {
        focusedSceneValue(
            \.favoriteTarget,
            foods.isEmpty ? nil : FavoriteTarget(foods: foods) {
                Favorites.toggle(foods, in: context, undoManager: undoManager)
            }
        )
    }
}

extension FocusedValues {
    @Entry var favoriteTarget: FavoriteTarget?
}
