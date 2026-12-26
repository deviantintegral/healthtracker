import Foundation
import HealthCore
import SwiftData

/// Why a recipe can't be shared as a file.
public enum RecipeShareProblem: Error, Equatable, Sendable {
    /// The food isn't a recipe.
    case notARecipe
    /// The recipe, or a recipe inside it, has an ingredient whose amount its
    /// food's current label can't convert. Sharing it would write numbers
    /// the recipient can't reproduce, so it needs fixing in the editor.
    case staleIngredient(recipeName: String)
    /// The recipe, or a recipe inside it, contains itself.
    case loop
}

/// Builds a `SharedRecipe` (the `.htrecipe` file's content) from one recipe.
/// Read-only.
///
/// The file holds the recipe, every recipe nested in it and every food its
/// ingredients use, mapped as the backup maps them (`BackupExporter`), minus
/// what is private to the sharer: notes, favourites, dates, ratings, links to
/// their restaurant menus, and the photo of a plain food. A recipe's own photo is shared.
@MainActor
public enum RecipeShareExporter {
    /// Why `recipe` can't be shared, or nil when it can: it isn't a recipe,
    /// it or a recipe inside it contains a loop, or it or a recipe inside it
    /// has a stale ingredient.
    public static func problem(for recipe: Food) -> RecipeShareProblem? {
        guard recipe.isRecipe else { return .notARecipe }
        // One fetch of the stored recipes' links for the whole walk: menus
        // and toolbars ask this on every render.
        let graph = recipe.modelContext.flatMap { try? RecipeStore.graph(in: $0) }
        var visited: Set<PersistentIdentifier> = []
        var queue = [recipe]
        while let current = queue.popLast() {
            guard current.isRecipe, visited.insert(current.persistentModelID).inserted else { continue }
            if graph?.containsLoop(through: current.persistentModelID) ?? false { return .loop }
            if !RecipeStore.staleIngredients(of: current).isEmpty { return .staleIngredient(recipeName: current.name) }
            queue.append(contentsOf: current.sortedIngredients.compactMap(\.food))
        }
        return nil
    }

    /// The file's content for `recipe`: the recipe first, then each
    /// ingredient's food in order (depth-first, nested recipes expanded in
    /// place), each food once, numbered `food-1`, `food-2`, … in that order.
    /// An ingredient whose food was deleted keeps no link and its snapshot.
    public static func sharedRecipe(for recipe: Food, exportedAt: Date = .now, appVersion: String? = nil) throws(RecipeShareProblem) -> SharedRecipe {
        if let problem = problem(for: recipe) { throw problem }
        var order: [Food] = []
        var foodIDs: [PersistentIdentifier: String] = [:]
        func visit(_ food: Food) {
            guard foodIDs[food.persistentModelID] == nil else { return }
            foodIDs[food.persistentModelID] = "food-\(order.count + 1)"
            order.append(food)
            for ingredient in food.isRecipe ? food.sortedIngredients : [] {
                if let child = ingredient.food { visit(child) }
            }
        }
        visit(recipe)
        return SharedRecipe(
            exportedAt: exportedAt,
            appVersion: appVersion,
            recipeID: foodIDs[recipe.persistentModelID],
            foods: order.map { shared(BackupExporter.record(for: $0, foodIDs: foodIDs), isRecipe: $0.isRecipe) }
        )
    }

    /// `record` without what is private to the sharer.
    private static func shared(_ record: HealthBackup.Food, isRecipe: Bool) -> HealthBackup.Food {
        var record = record
        record.notes = nil
        record.isFavorite = nil
        record.createdAt = nil
        record.modifiedAt = nil
        record.rating = nil
        // It names an item in the sharer's own menus, which aren't in the file.
        record.menuItemID = nil
        if !isRecipe { record.thumbnail = nil }
        // The label's values travel in the record; the photo of it stays.
        record.panelPhoto = nil
        record.ingredients = record.ingredients?.map { ingredient in
            var ingredient = ingredient
            ingredient.createdAt = nil
            return ingredient
        }
        return record
    }

    /// A file name for `recipe`: its name without characters a file name
    /// can't hold, at most 100 characters, and the `.htrecipe` extension.
    public static func fileName(for recipe: Food) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters)
        let cleaned = String(String.UnicodeScalarView(recipe.name.unicodeScalars.map { forbidden.contains($0) ? "-" : $0 }))
        var base = String(cleaned.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // A name of only dots would be a hidden or relative path.
        if base.isEmpty || base.allSatisfy({ $0 == "." }) { base = "Recipe" }
        return base + ".htrecipe"
    }
}
