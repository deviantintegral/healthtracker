import Foundation
import HealthCore
import os
import SwiftData

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "ReferenceFoods")

/// Copies bundled reference foods into the user's foods. This is the only
/// way reference copies are written: using a reference food (logging it,
/// adding it to a recipe, favouriting it, or Add to My Foods) goes through
/// `food(for:in:)`, so each reference food has one copy per library.
@MainActor
public enum ReferenceFoodStore {
    /// The user's copy of `reference`, created if there is none.
    ///
    /// If sync has made several copies, the oldest is returned, so every
    /// device picks the same one. A new copy has the published name, no
    /// brand or notes, values per 100 g, the portions as serving sizes and
    /// the nutrients. After that it is an ordinary food the user can edit.
    ///
    /// It doesn't save. Wrap it and what follows (logging an entry, adding
    /// an ingredient) in one `ModelContext.edit(undoManager:_:)`, so one
    /// Undo removes both.
    public static func food(for reference: ReferenceFood, in context: ModelContext) -> Food {
        if let existing = existingCopy(of: reference.id, in: context) {
            return existing
        }

        let food = Food(
            name: reference.name,
            labelBasis: reference.labelBasis,
            servingSizes: reference.portions,
            nutrients: reference.nutrients
        )
        food.referenceID = reference.id
        context.insert(food)
        return food
    }

    /// The copy of the reference food `referenceID` that `food(for:in:)`
    /// would return, without making one: the oldest, if sync has made
    /// several. A lookup error is logged and treated as no copy.
    public static func existingCopy(of referenceID: String, in context: ModelContext) -> Food? {
        let descriptor = FetchDescriptor<Food>(
            predicate: #Predicate { $0.referenceID == referenceID },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        do {
            return try context.fetch(descriptor).first { !$0.isDeleted }
        } catch {
            logger.error("Couldn't look up a reference food's copy: \(error, privacy: .public)")
            return nil
        }
    }
}
