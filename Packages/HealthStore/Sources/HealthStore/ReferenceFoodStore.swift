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
        let id = reference.id
        let descriptor = FetchDescriptor<Food>(
            predicate: #Predicate { $0.referenceID == id },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        do {
            if let existing = try context.fetch(descriptor).first(where: { !$0.isDeleted }) {
                return existing
            }
        } catch {
            logger.error("Couldn't look up a reference food's copy, so making a new one: \(error, privacy: .public)")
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
}
