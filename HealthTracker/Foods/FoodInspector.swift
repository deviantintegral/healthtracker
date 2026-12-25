import HealthCore
import HealthStore
import LabelScanning
import SwiftUI

/// The inspector's view of one of the user's foods or recipes: its photo,
/// details, ingredients and nutrients, with Edit… to open the editor. It
/// never writes the food; saves go through the editor sheets.
struct FoodInspector: View {
    let food: Food
    let onEdit: () -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    /// The food's photos being shown full size in Quick Look.
    @State private var photoPreview: PhotoPreviewRequest?

    var body: some View {
        InspectorPane(title: food.name, summary: food.brand) {
            // At the top: a form loads rows lazily on iPad, and a long
            // recipe would push it out of reach.
            Section {
                Button("Edit…", action: onEdit)
                    .accessibilityIdentifier("inspector-food-edit")
            }
            // Deleted in another window, the food can be drawn once more
            // before the selection drops it. Reading its photo then crashes.
            if !food.isDeleted, food.modelContext != nil, let data = food.thumbnailData {
                Section {
                    // Opens the photo (and a scanned food's nutrition
                    // panel) full size in Quick Look.
                    Button {
                        photoPreview = .food(name: food.name, front: data, panel: food.panelPhotoData)
                    } label: {
                        FoodInspectorPhoto(data: data)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(food.isRecipe ? "Recipe photo" : "Product photo")
                    .accessibilityHint("Shows the photo full size.")
                    .accessibilityIdentifier("inspector-food-photo")
                }
            }
            Section {
                details
                LabeledContent("Logged", value: food.loggedDescription)
                    .accessibilityIdentifier("inspector-food-logged")
                if food.isRecipe {
                    StaleIngredientsWarning(recipe: food)
                }
            }
            if food.isRecipe {
                ingredients
            }
            nutrients
        }
        .photoPreview($photoPreview)
    }

    @ViewBuilder
    private var details: some View {
        LabeledContent("Favourite", value: food.isFavorite ? String(localized: "Yes") : String(localized: "No"))
        if let servings = food.recipeServings {
            LabeledContent("Servings", value: servings.formatted())
            if let grams = food.recipeCookedWeightGrams {
                LabeledContent("Cooked Weight", value: "\(grams.formatted()) g")
            }
            if let rating = RecipeRating.normalized(food.rating) {
                LabeledContent("Rating") {
                    Text(verbatim: "★ \(rating)")
                        .accessibilityLabel("Rated \(rating) of 5")
                }
            }
        } else {
            LabeledContent("Label", value: basisDescription)
            ForEach(food.servingSizes, id: \.name) { serving in
                LabeledContent(PortionText.tidied(serving.name), value: amountText(for: serving))
            }
        }
    }

    private var ingredients: some View {
        Section("Ingredients") {
            let rows = food.sortedIngredients
            if rows.isEmpty {
                Text("No ingredients.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(rows) { ingredient in
                    LabeledContent {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(ingredient.amount.displayText)
                            if ingredient.food == nil {
                                Text("Deleted")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .multilineTextAlignment(.trailing)
                    } label: {
                        Text(ingredient.snapshot.name)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("inspector-ingredient-\(ingredient.snapshot.name)")
                }
            }
        }
    }

    private var nutrients: some View {
        Section(nutrientsTitle) {
            let known = food.nutrients.knownNutrients
            if known.isEmpty {
                Text("No nutrients recorded.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(known) { nutrient in
                    InspectorNutrientRow(
                        nutrient: nutrient,
                        amount: food.nutrients[nutrient] ?? 0,
                        incomplete: food.incompleteNutrients.contains(nutrient),
                        energyUnit: energyUnit
                    )
                }
            }
        }
    }

    /// "Per 1 cup", "Per 100 g" or "Per 100 ml".
    private var basisDescription: String {
        switch food.labelBasis {
        case .serving(let serving): String(localized: "Per \(serving.name)")
        case .per100Grams: String(localized: "Per 100 g")
        case .per100Milliliters: String(localized: "Per 100 ml")
        }
    }

    private var nutrientsTitle: String {
        if food.isRecipe {
            return String(localized: "Nutrients per serving")
        }
        return switch food.labelBasis {
        case .serving(let serving): String(localized: "Nutrients per \(serving.name)")
        case .per100Grams: String(localized: "Nutrients per 100 g")
        case .per100Milliliters: String(localized: "Nutrients per 100 ml")
        }
    }

    private func amountText(for serving: ServingSize) -> String {
        if let grams = serving.grams {
            "\(grams.formatted()) g"
        } else if let milliliters = serving.milliliters {
            "\(milliliters.formatted()) ml"
        } else {
            "—"
        }
    }
}

/// A food's photo at inspector size, decoded off the body.
private struct FoodInspectorPhoto: View {
    let data: Data
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 180)
                    .clipShape(.rect(cornerRadius: 8))
            } else {
                Rectangle()
                    .fill(.quaternary)
                    .frame(height: 120)
                    .clipShape(.rect(cornerRadius: 8))
            }
        }
        .task(id: data) {
            image = LabelImage.load(data: data, maxPixelSize: 600)
        }
    }
}
