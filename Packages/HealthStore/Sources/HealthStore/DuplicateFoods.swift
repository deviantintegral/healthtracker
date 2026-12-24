import Foundation
import HealthCore
import SwiftData

/// An existing food that is probably the same product as a draft.
public struct DuplicateFood {
    public let food: Food
    public let score: Double
    public let reasons: DuplicateReasons
}

/// What merging foods into a kept food will do, for the merge sheet to
/// explain and for `Food.merge` to apply.
public struct FoodMerge {
    /// A blank field on the kept food that a merged food fills.
    public enum Field: Sendable, CaseIterable {
        /// The photo: the front (`thumbnailData`) and, with it, the same
        /// food's nutrition panel (`panelPhotoData`).
        case thumbnail
        case brand
        case notes
        /// A recipe's method, filled only when the kept food is a recipe.
        case recipeMethod
        /// A recipe's source link, filled only when the kept food is a
        /// recipe.
        case recipeSourceURL
        /// A recipe's star rating, filled only from another recipe.
        case rating
    }

    public let kept: Food
    /// The foods to merge into `kept` and delete, most-logged first.
    public let merged: [Food]
    /// Blank fields on `kept` and the food each is filled from.
    public let filled: [(field: Field, from: Food)]

    /// Whether `kept` becomes a favourite because a merged food is one.
    public var makesFavorite: Bool { !kept.isFavorite && merged.contains(where: \.isFavorite) }

    /// Log entries that will point to `kept`.
    public var repointedEntryCount: Int { merged.reduce(0) { $0 + $1.loggedEntryCount } }

    /// Recipe ingredients that will use `kept` instead of a merged food.
    public var repointedIngredientCount: Int {
        merged.reduce(0) { $0 + ($1.usedIn ?? []).filter { !$0.isDeleted }.count }
    }

    /// Whether the merge would make a recipe contain itself: `kept` is a
    /// recipe that contains a merged food, directly or through another
    /// recipe. `Food.merge` refuses such a merge.
    public let createsLoop: Bool

    /// Plans merging `foods` into `kept`. `kept` may be in `foods`; it is
    /// never merged into itself.
    @MainActor
    public init(keeping kept: Food, merging foods: [Food]) {
        self.kept = kept
        let keptID = kept.persistentModelID
        var seen = Set<PersistentIdentifier>()
        let others = foods.filter { $0.persistentModelID != keptID && seen.insert($0.persistentModelID).inserted }
        // Most-logged first; equal counts keep the caller's order.
        let merged = others.enumerated()
            .sorted { $0.element.loggedEntryCount != $1.element.loggedEntryCount ? $0.element.loggedEntryCount > $1.element.loggedEntryCount : $0.offset < $1.offset }
            .map(\.element)
        self.merged = merged

        var filled: [(field: Field, from: Food)] = []
        if kept.thumbnailData == nil, let donor = merged.first(where: { $0.thumbnailData != nil }) {
            filled.append((.thumbnail, donor))
        }
        if kept.brand.isBlank, let donor = merged.first(where: { !$0.brand.isBlank }) {
            filled.append((.brand, donor))
        }
        if kept.notes.isBlank, let donor = merged.first(where: { !$0.notes.isBlank }) {
            filled.append((.notes, donor))
        }
        // Only the recipe editor shows a method, link and rating, so a
        // plain food never gets them.
        if kept.isRecipe {
            if kept.recipeMethod.isBlank, let donor = merged.first(where: { !$0.recipeMethod.isBlank }) {
                filled.append((.recipeMethod, donor))
            }
            if kept.recipeSourceURL.isBlank, let donor = merged.first(where: { !$0.recipeSourceURL.isBlank }) {
                filled.append((.recipeSourceURL, donor))
            }
            if RecipeRating.normalized(kept.rating) == nil,
               let donor = merged.first(where: { $0.isRecipe && RecipeRating.normalized($0.rating) != nil }) {
                filled.append((.rating, donor))
            }
        }
        self.filled = filled
        if let context = kept.modelContext {
            createsLoop = RecipeStore.mergeCreatesLoop(keeping: kept, merging: merged, in: context)
        } else {
            createsLoop = false
        }
    }
}

extension Food {
    /// The food as the duplicate matcher sees it, barcode included, so a
    /// food with a scan's barcode is offered first.
    public var matchDescription: FoodMatchDescription {
        FoodMatchDescription(name: name, brand: brand, labelBasis: labelBasis, servingSizes: servingSizes, nutrients: nutrients, barcode: barcode)
    }

    /// How many log entries point to this food.
    public var loggedEntryCount: Int { entries?.count ?? 0 }

    /// Existing foods that are probably the same product as `draft`, best
    /// first, at most `DuplicateMatcher.maxCandidates`. The food list is
    /// small enough to score in memory. Recipes are never candidates: a
    /// label isn't a home recipe, and Update Existing would overwrite the
    /// nutrition calculated from its ingredients. `isIncluded` leaves out
    /// other foods before the best are picked.
    public static func duplicateCandidates(
        for draft: FoodMatchDescription, in context: ModelContext, where isIncluded: (Food) -> Bool = { _ in true }
    ) throws -> [DuplicateFood] {
        try matches(in: context, where: isIncluded) { DuplicateMatcher.candidates(for: draft, among: $0) }
    }

    /// The foods New Food can say the user already has, best first: the
    /// candidates with the draft's name (`DuplicateMatcher.alreadyHave`).
    public static func alreadyHave(_ draft: FoodMatchDescription, in context: ModelContext) throws -> [DuplicateFood] {
        try matches(in: context) { DuplicateMatcher.alreadyHave(draft, among: $0) }
    }

    private static func matches(
        in context: ModelContext,
        where isIncluded: (Food) -> Bool = { _ in true },
        using matcher: ([(id: PersistentIdentifier, food: FoodMatchDescription)]) -> [DuplicateCandidate<PersistentIdentifier>]
    ) throws -> [DuplicateFood] {
        let foods = try context.fetch(byName).filter { !$0.isRecipe && isIncluded($0) }
        let byID = Dictionary(foods.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        let candidates = matcher(foods.map { (id: $0.persistentModelID, food: $0.matchDescription) })
        return candidates.compactMap { candidate in
            byID[candidate.id].map { DuplicateFood(food: $0, score: candidate.score, reasons: candidate.reasons) }
        }
    }

    /// Update Existing: replaces the label (basis, serving sizes and
    /// nutrients) with a reviewed scan's, the thumbnail with the scan's
    /// front photo when it has one, and the panel photo with the scan's
    /// nutrition panel when it has one. The name, brand and notes stay, and log
    /// entries keep their snapshots, so history doesn't change. Recipes
    /// containing the food are recalculated, as after any food edit.
    @MainActor
    public func replaceLabel(basis: LabelBasis, servingSizes: [ServingSize], nutrients: NutrientValues, thumbnailData: Data?, panelPhotoData: Data? = nil) {
        labelBasis = basis
        self.servingSizes = servingSizes
        self.nutrients = nutrients
        if let thumbnailData {
            self.thumbnailData = thumbnailData
        }
        if let panelPhotoData {
            self.panelPhotoData = panelPhotoData
        }
        modifiedAt = .now
        if let modelContext {
            RecipeStore.foodDidChange(self, in: modelContext)
        }
    }

    /// Merges foods into the kept one: every log entry of a merged food
    /// points to the kept food (its logged snapshot is unchanged), the kept
    /// food's blank thumbnail (with that food's panel photo), brand and
    /// notes (and a kept recipe's blank
    /// method and source link) are filled from the merged foods
    /// (most-logged first), and the merged foods are deleted. The kept
    /// food's other values are unchanged. Recipe ingredients that used a
    /// merged food use the kept one, and their recipes are recalculated.
    /// A merge that would make a recipe contain itself (`createsLoop`)
    /// changes nothing. The kept food keeps its own `referenceID`: a
    /// merged reference copy's isn't moved, because the kept food's values
    /// didn't come from that reference food. A barcode is different: it
    /// names the product, so the kept food takes a merged food's barcode
    /// when it has none, and pending label scans for the merged foods move
    /// to it.
    ///
    /// Wrap the call in one `ModelContext.edit(undoManager:_:)` so the merge
    /// is a single undo step.
    @MainActor
    public static func merge(_ merge: FoodMerge, in context: ModelContext) {
        guard !merge.createsLoop else { return }
        let kept = merge.kept
        for (field, donor) in merge.filled {
            switch field {
            case .thumbnail:
                // Front and panel are one photo: the panel comes from the
                // same food as the front. A panel the kept food already has
                // (a panel-only scan) stays, and a recipe never gets one.
                kept.thumbnailData = donor.thumbnailData
                if kept.panelPhotoData == nil, !kept.isRecipe {
                    kept.panelPhotoData = donor.panelPhotoData
                }
            case .brand: kept.brand = donor.brand
            case .notes: kept.notes = donor.notes
            case .recipeMethod: kept.recipeMethod = donor.recipeMethod
            case .recipeSourceURL: kept.recipeSourceURL = donor.recipeSourceURL
            case .rating: kept.rating = RecipeRating.normalized(donor.rating)
            }
        }
        // A favourite stays a favourite, whichever food is kept.
        let makesFavorite = merge.makesFavorite
        if makesFavorite {
            kept.isFavorite = true
        }
        if !merge.filled.isEmpty || makesFavorite {
            kept.modifiedAt = .now
        }
        RecipeStore.repointIngredients(from: merge.merged, to: kept)
        for food in merge.merged {
            // Copy first: setting the link removes the entry from `entries`.
            for entry in Array(food.entries ?? []) {
                entry.food = kept
            }
            // Pending corrections now check the kept food, and its barcode
            // keeps finding it.
            for scan in Array(food.pendingScans ?? []) {
                scan.food = kept
            }
            if kept.barcode == nil, let barcode = food.barcode {
                kept.barcode = barcode
            }
            context.delete(food)
        }
        RecipeStore.foodDidChange(kept, in: context)
    }
}

private extension Optional where Wrapped == String {
    var isBlank: Bool { self?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true }
}
