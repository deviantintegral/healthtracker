import HealthCore
import HealthStore
import LabelScanning
import SwiftData
import SwiftUI

/// One of the user's foods or recipes, read-only: its photo, servings,
/// ingredients, method, nutrients and notes, with Log… and Edit…. It is the
/// inspector's content on the Mac and iPad, and `FoodDetailScreen`'s on
/// iPhone. It never writes the food: the actions open the presenter's sheets.
struct FoodDetail: View {
    let food: Food
    /// `nil` where Edit is elsewhere (`FoodDetailScreen`'s toolbar).
    var onEdit: (() -> Void)?
    let onLog: () -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    /// The food's photos being shown full size in Quick Look.
    @State private var photoPreview: PhotoPreviewRequest?

    var body: some View {
        InspectorPane(title: food.name, summary: food.brand) {
            // At the top: a form loads rows lazily on iPad, and a long
            // recipe would push it out of reach.
            Section {
                Button("Log…", action: onLog)
                    .accessibilityIdentifier("food-detail-log")
                if let onEdit {
                    Button("Edit…", action: onEdit)
                        .accessibilityIdentifier("inspector-food-edit")
                }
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
                        FoodDetailPhoto(data: data)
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
                    // A new row for each value, as for the amount form's
                    // Energy: on macOS the row's accessibility value
                    // sometimes kept "Never logged" after Log…, though the
                    // screen showed "Logged once".
                    .id(food.loggedDescription)
                if food.isRecipe {
                    StaleIngredientsWarning(recipe: food)
                }
            }
            if food.isRecipe {
                ingredients
                method
            }
            nutrients
            if let notes = food.notes?.nonBlank {
                Section("Notes") {
                    Text(notes)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("food-detail-notes")
                }
            }
            if food.isRecipe, let source = food.recipeSourceURL?.nonBlank {
                Section("Source") {
                    recipeSource(source)
                        .accessibilityIdentifier("food-detail-source")
                }
            }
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

    /// Before the nutrients: it's what someone cooking from it reads.
    @ViewBuilder
    private var method: some View {
        if let method = food.recipeMethod?.nonBlank {
            Section("Method") {
                Text(method)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("food-detail-method")
            }
        }
    }

    /// A web link when the source is one, else what was typed.
    @ViewBuilder
    private func recipeSource(_ source: String) -> some View {
        if let url = URL(string: source), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) {
            Link(source, destination: url)
        } else {
            Text(source)
                .textSelection(.enabled)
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

    /// Rounded to one decimal, only where shown: a copied Reference Food
    /// keeps its published weight (46.07 g).
    private func amountText(for serving: ServingSize) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
        return if let grams = serving.grams {
            "\(grams.formatted(format)) g"
        } else if let milliliters = serving.milliliters {
            "\(milliliters.formatted(format)) ml"
        } else {
            "—"
        }
    }
}

/// A food's photo at the detail's size, decoded off the body.
private struct FoodDetailPhoto: View {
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

extension String {
    /// The text without surrounding blanks, or `nil` if nothing is left.
    fileprivate var nonBlank: String? {
        let text = trimmed
        return text.isEmpty ? nil : text
    }
}

#if os(iOS)
/// A food or recipe's details pushed over the Foods list, where there's no
/// room for the inspector (iPhone, compact iPad). Its only write is the
/// Favourite button's. Edit and Log… call back to Foods, which presents
/// every sheet.
struct FoodDetailScreen: View {
    let food: Food
    let onEdit: () -> Void
    let onLog: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        FoodDetail(food: food, onLog: onLog)
            .navigationTitle(food.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button(Favorites.title(for: [food]), systemImage: Favorites.systemImage(for: [food])) {
                        Favorites.toggle([food], in: modelContext, undoManager: undoManager)
                    }
                    .accessibilityIdentifier("food-detail-favorite")
                    // Not for a food deleted while the screen is closing.
                    if food.isRecipe, !food.isDeleted, food.modelContext != nil, RecipeShareExporter.problem(for: food) == nil {
                        ShareRecipeButton(recipe: food)
                    }
                }
                ToolbarSpacer(.fixed, placement: .primaryAction)
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit", action: onEdit)
                        .accessibilityIdentifier("food-detail-edit")
                }
            }
    }
}
#endif
