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


    /// The most foods a file may hold, recipes and plain foods together.
    /// A real recipe uses a few dozen; the caps keep a hostile file from
    /// making decoding or planning slow, and bound how deeply recipes nest.
    static let maximumFoods = 2000
    /// The most recipes (the shared one and those nested in it).
    static let maximumRecipes = 200
    /// The most ingredients in one recipe.
    static let maximumIngredients = 500
    /// The largest any number in the file may be: an amount, a serving's
    /// weight or volume, a servings count, a cooked weight or a nutrient
    /// value. Real values are far smaller; this keeps sums finite.
    static let maximumValue = 1_000_000.0
    /// The largest recipe photo kept. The app writes small thumbnails; a
    /// larger photo, or one that isn't a JPEG, is dropped rather than
    /// refusing the file.
    static let maximumPhotoSize = 1024 * 1024

    /// Whether `data` is a zip archive holding `recipe.json` (at the top or
    /// in one folder), judged by content alone: what opening a file uses to
    /// choose between a recipe and a backup. It reads only the archive's
    /// list of names, and doesn't validate the file; `decode(_:)` does.
    public static func isRecipeFile(_ data: Data) -> Bool {
        guard data.count <= maximumFileSize, ZipArchive.isZip(data), let names = try? ZipArchive.entryNames(data) else { return false }
        return HealthBackupCodec.documentFolder(named: documentName, in: names) != nil
    }

    /// Decodes and validates a recipe file. The result holds only the
    /// foods the root reaches, in file order, and declares this app's
    /// `formatVersion`.
    public static func decode(_ data: Data) throws(SharedRecipeError) -> SharedRecipe {
        guard data.count <= maximumFileSize else { throw .tooLarge }
        guard ZipArchive.isZip(data) else { throw .notARecipe }
        let entries: [String: Data]
        do {
            // The entries may expand to a few times the file's size at most.
            entries = try ZipArchive.read(data, maximumTotalSize: 4 * maximumFileSize)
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
        // Checked before any walk over the foods.
        guard recipe.foods.count <= maximumFoods,
              recipe.foods.filter(\.isRecipe).count <= maximumRecipes,
              recipe.foods.allSatisfy({ ($0.ingredients?.count ?? 0) <= maximumIngredients })
        else { throw .damaged }
        recipe.formatVersion = SharedRecipe.currentFormatVersion
        let inUse = Set(recipe.foodsInUse.compactMap(\.id))
        recipe.foods = recipe.foods.filter { $0.id.map(inUse.contains) ?? false }
        guard isValid(recipe) else { throw .damaged }
        for index in recipe.foods.indices {
            let food = recipe.foods[index]
            if let photo = food.thumbnail, !food.isRecipe || !isAcceptablePhoto(photo) {
                recipe.foods[index].thumbnail = nil
            }
            // A shared recipe never carries a label photo.
            recipe.foods[index].panelPhoto = nil
        }
        return recipe
    }

    /// Whether every food in `recipe` (all reached from the root) can be
    /// imported and calculated, with finite results.
    private static func isValid(_ recipe: SharedRecipe) -> Bool {
        guard let root = recipe.root, root.isRecipe else { return false }
        let ids = recipe.foods.compactMap(\.id)
        guard Set(ids).count == recipe.foods.count else { return false }
        let index = Dictionary(recipe.foods.compactMap { food in food.id.map { ($0, food) } }, uniquingKeysWith: { first, _ in first })
        guard recipe.foods.allSatisfy({ isValid($0, index: index) }) else { return false }
        let graph = RecipeGraph(recipes: recipe.foods.filter(\.isRecipe).map { food in
            (recipe: food.id ?? "", ingredients: (food.ingredients ?? []).compactMap(\.foodID))
        })
        // A loop anywhere passes through the root's recipes, so checking
        // each once finds it; the recipe count is capped above.
        guard !recipe.importOrder.contains(where: graph.containsLoop(through:)) else { return false }
        // What the import will calculate, from the file's own labels: every
        // recipe must work out, with finite values.
        return recipe.preview(labels: [:]).values.allSatisfy { calculation in
            calculation.isValid && calculation.perServing.knownNutrients.allSatisfy { calculation.perServing[$0]?.isFinite ?? true }
        }
    }

    private static func isValid(_ food: HealthBackup.Food, index: [String: HealthBackup.Food]) -> Bool {
        guard let name = food.name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let basis = food.labelBasis, isValid(basis), let nutrients = food.nutrients, isValid(nutrients),
              (food.servingSizes ?? []).allSatisfy(isValid)
        else { return false }
        guard food.isRecipe else { return true }
        guard let servings = food.recipeServings, servings > 0, servings <= maximumValue else { return false }
        if let weight = food.recipeCookedWeightGrams, !(weight > 0 && weight <= maximumValue) { return false }
        guard let ingredients = food.ingredients, !ingredients.isEmpty else { return false }
        return ingredients.allSatisfy { isValid($0, index: index) }
    }

    /// The amount is above zero and converts against the label the import
    /// will use for the ingredient's food: a nested recipe's calculated
    /// serving (as `RecipeStore` stores it), a plain food's label in the
    /// file, or the ingredient's snapshot when the sender had deleted the
    /// food.
    private static func isValid(_ ingredient: HealthBackup.RecipeIngredient, index: [String: HealthBackup.Food]) -> Bool {
        guard let amount = ingredient.amount, amount.isAboveZero, amountValue(amount) <= maximumValue else { return false }
        let basis: LabelBasis
        let servings: [ServingSize]
        if let id = ingredient.foodID {
            guard let food = index[id], let label = SharedRecipe.Label(food) else { return false }
            if food.isRecipe, let count = food.recipeServings, count > 0 {
                basis = .serving(ServingSize(name: RecipeCalculator.servingName, grams: food.recipeCookedWeightGrams.map { $0 / count }))
                servings = []
            } else {
                basis = label.basis
                servings = label.servingSizes
            }
        } else {
            guard let snapshot = SharedRecipe.Label(snapshot: ingredient), isValid(snapshot.basis), isValid(snapshot.nutrients),
                  snapshot.servingSizes.allSatisfy(isValid)
            else { return false }
            basis = snapshot.basis
            servings = snapshot.servingSizes
        }
        return ServingScaler.canScale(amount, basis: basis, servings: servings)
    }

    private static func amountValue(_ amount: EntryAmount) -> Double {
        switch amount {
        case .servings(let count, _): count
        case .grams(let value), .milliliters(let value): value
        }
    }

    private static func isValid(_ basis: LabelBasis) -> Bool {
        if case .serving(let serving) = basis { return isValid(serving) }
        return true
    }

    /// A serving's weight and volume, when stated, are above zero and
    /// within bounds.
    private static func isValid(_ serving: ServingSize) -> Bool {
        [serving.grams, serving.milliliters].allSatisfy { value in
            value.map { $0 > 0 && $0 <= maximumValue } ?? true
        }
    }

    /// Every value is zero or more and within bounds (NaN fails both).
    private static func isValid(_ nutrients: NutrientValues) -> Bool {
        nutrients.knownNutrients.allSatisfy { nutrient in
            nutrients[nutrient].map { $0 >= 0 && $0 <= maximumValue } ?? true
        }
    }

    /// A JPEG (by its start-of-image marker) no larger than the cap.
    private static func isAcceptablePhoto(_ data: Data) -> Bool {
        data.count <= maximumPhotoSize && data.prefix(3).elementsEqual([0xFF, 0xD8, 0xFF])
    }
}
