import HealthStore
import SwiftUI

/// Names a recipe's ingredients whose amounts no longer convert because
/// their food's label changed ("Check amount: Rolled oats"), so the
/// recipe's nutrition is still based on the old label. Shows nothing for a
/// recipe without any, or for a food that isn't a recipe.
///
/// Derived from the stored rows and their live foods each time the view
/// draws (`RecipeStore.staleIngredients(of:)`), so it appears after a label
/// edit from any path and goes away when the amount is fixed in the recipe
/// editor or the label is changed back. Shown in the Foods list's rows;
/// use it wherever else a recipe is shown.
struct StaleIngredientsWarning: View {
    let recipe: Food

    var body: some View {
        let names = RecipeStore.staleIngredients(of: recipe).compactMap { $0.food?.name }
        if !names.isEmpty {
            Label {
                Text(Self.message(names))
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .font(.subheadline)
            // Long ingredient lists wrap rather than truncate.
            .fixedSize(horizontal: false, vertical: true)
            // Reachable where the view isn't combined into its row; Foods
            // rows combine it, so VoiceOver reads it with the row.
            .accessibilityIdentifier("food-attention-\(recipe.name)")
        }
    }

    /// "Check amount: Rolled oats", or "Check amounts: Rolled oats, Milk".
    private static func message(_ names: [String]) -> String {
        names.count == 1
            ? String(localized: "Check amount: \(names[0])")
            : String(localized: "Check amounts: \(names.joined(separator: ", "))")
    }
}
