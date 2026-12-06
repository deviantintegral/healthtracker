import Foundation

/// Why a file couldn't be read as a shared recipe. A recipe file is
/// imported whole or not at all.
public enum SharedRecipeError: Error, Equatable, Sendable {
    /// The file isn't a HealthTracker recipe file.
    case notARecipe
    /// The file is a HealthTracker backup (Restore from Backup reads it).
    case isBackup
    /// The file is a recipe file, but a required part is missing, an
    /// ingredient can't be calculated, or a recipe contains itself.
    case damaged
    /// A newer app wrote the file in a format version this app can't read.
    case newerVersion(Int)
    /// The file is over `SharedRecipeCodec.maximumFileSize`.
    case tooLarge
}

/// Reads and writes `SharedRecipe` files (`.htrecipe`).
///
/// The file is a zip archive like a version-2 backup (`HealthBackupCodec`,
/// whose JSON conventions and photo handling it shares): `recipe.json`
/// first, deflated, then each photo as a stored JPEG under `photos/`, its
/// field holding the path. A missing photo reads as none.
///
/// Decoding validates the whole file, so the importer can rely on it: the
/// root is a recipe, every food the root reaches has its required fields,
/// every ingredient's amount converts against its food in the file (or
/// its snapshot), and no recipe contains itself.
public enum SharedRecipeCodec {
    /// The JSON document's name in the archive.
    static let documentName = "recipe.json"

    /// The largest file decoded. A recipe with its photo is a few hundred
    /// kilobytes; this only stops a hostile or mistaken file being read.
    public static let maximumFileSize = 50 * 1024 * 1024

    /// Writes the archive. The same recipe always gives the same bytes:
    /// every entry is dated `exportedAt`.
    public static func encode(_ recipe: SharedRecipe) throws -> Data {
        try HealthBackupCodec.archive(
            recipe, named: documentName, photos: HealthBackupCodec.PhotoFiles(foods: recipe.foods), modified: recipe.exportedAt
        )
    }

    /// Whether `data` is a zip archive holding `recipe.json` (at the top or
    /// in one folder), judged by content alone: what opening a file uses to
    /// choose between a recipe and a backup. It doesn't validate the file;
    /// `decode(_:)` does.
    public static func isRecipeFile(_ data: Data) -> Bool {
        guard data.count <= maximumFileSize, ZipArchive.isZip(data), let entries = try? ZipArchive.read(data) else { return false }
        return HealthBackupCodec.documentFolder(named: documentName, in: entries.keys) != nil
    }

    /// Decodes and validates a recipe file. The result holds only the
    /// foods the root reaches, in file order, and declares this app's
    /// `formatVersion`.
    public static func decode(_ data: Data) throws(SharedRecipeError) -> SharedRecipe {
        guard data.count <= maximumFileSize else { throw .tooLarge }
        guard ZipArchive.isZip(data) else { throw .notARecipe }
        let entries: [String: Data]
        do {
            entries = try ZipArchive.read(data)
        } catch {
            throw .damaged
        }
        guard let folder = HealthBackupCodec.documentFolder(named: documentName, in: entries.keys),
              let document = entries[folder + documentName]
        else {
            if HealthBackupCodec.documentFolder(named: HealthBackupCodec.documentName, in: entries.keys) != nil { throw .isBackup }
            throw .notARecipe
        }

        guard let header = try? JSONDecoder().decode(HealthBackupCodec.Header.self, from: document),
              header.format == SharedRecipe.formatMarker
        else { throw .notARecipe }
        guard let version = header.formatVersion, version >= 1 else { throw .damaged }
        guard version <= SharedRecipe.currentFormatVersion else { throw .newerVersion(version) }

        var recipe: SharedRecipe
        do {
            let photos = HealthBackupCodec.files(in: entries, under: folder)
            recipe = try HealthBackupCodec.decoder(photos: photos).decode(SharedRecipe.self, from: document)
        } catch {
            throw .damaged
        }
        recipe.formatVersion = SharedRecipe.currentFormatVersion
        let inUse = Set(recipe.foodsInUse.compactMap(\.id))
        recipe.foods = recipe.foods.filter { $0.id.map(inUse.contains) ?? false }
        guard isValid(recipe) else { throw .damaged }
        return recipe
    }

    /// Whether every food in `recipe` (all reached from the root) can be
    /// imported and calculated.
    private static func isValid(_ recipe: SharedRecipe) -> Bool {
        guard let root = recipe.root, root.isRecipe else { return false }
        let ids = recipe.foods.compactMap(\.id)
        guard Set(ids).count == recipe.foods.count else { return false }
        guard recipe.foods.allSatisfy({ isValid($0, in: recipe) }) else { return false }
        let graph = RecipeGraph(recipes: recipe.foods.filter(\.isRecipe).map { food in
            (recipe: food.id ?? "", ingredients: (food.ingredients ?? []).compactMap(\.foodID))
        })
        return !recipe.importOrder.contains(where: graph.containsLoop(through:))
    }

    private static func isValid(_ food: HealthBackup.Food, in recipe: SharedRecipe) -> Bool {
        guard let name = food.name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              food.labelBasis != nil, food.nutrients != nil
        else { return false }
        guard food.isRecipe else { return true }
        guard let servings = food.recipeServings, servings > 0, servings.isFinite else { return false }
        if let weight = food.recipeCookedWeightGrams, !(weight > 0 && weight.isFinite) { return false }
        guard let ingredients = food.ingredients, !ingredients.isEmpty else { return false }
        return ingredients.allSatisfy { isValid($0, in: recipe) }
    }

    /// The amount is above zero and converts against the ingredient's food
    /// as the file stores it (a nested recipe's stored serving), or against
    /// its snapshot when the sender had deleted the food.
    private static func isValid(_ ingredient: HealthBackup.RecipeIngredient, in recipe: SharedRecipe) -> Bool {
        guard let amount = ingredient.amount, amount.isAboveZero else { return false }
        let label: SharedRecipe.Label?
        if let id = ingredient.foodID {
            guard let food = recipe.food(id: id) else { return false }
            label = SharedRecipe.Label(food)
        } else {
            label = SharedRecipe.Label(snapshot: ingredient)
        }
        guard let label else { return false }
        return ServingScaler.canScale(amount, basis: label.basis, servings: label.servingSizes)
    }
}
