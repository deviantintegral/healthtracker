import AppIntents
import HealthIntents
import HealthStore
import SwiftUI

extension View {
    /// Marks a Log row as this logged food, so Siri can act on what's on
    /// screen ("delete that", "change the second one"). Changes nothing
    /// visible.
    func siriEntity(_ entry: FoodEntry) -> some View {
        appEntityIdentifier(EntityIdentifier(for: FoodEntryEntity.self, identifier: EntityID.string(for: entry.persistentModelID)))
    }

    /// Marks a Weight row as this weight, for Siri.
    func siriEntity(_ weight: WeightEntry) -> some View {
        appEntityIdentifier(EntityIdentifier(for: WeightEntryEntity.self, identifier: EntityID.string(for: weight.persistentModelID)))
    }
}
