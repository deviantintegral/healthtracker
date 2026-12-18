import Foundation
import HealthCore
import HealthStore

/// An editable copy of a food's fields. The food form edits a draft, and
/// nothing touches the store until Save. Label scanning builds drafts too.
struct FoodDraft: Equatable {
    enum BasisKind: String, CaseIterable, Identifiable {
        case serving
        case per100Grams
        case per100Milliliters

        var id: Self { self }

        var title: String {
            switch self {
            case .serving: String(localized: "Per Serving")
            case .per100Grams: String(localized: "Per 100 g")
            case .per100Milliliters: String(localized: "Per 100 ml")
            }
        }
    }

    var name = ""
    var brand = ""
    var notes = ""
    var basisKind = BasisKind.serving
    var servingName = String(localized: "1 serving")
    var servingGrams: Double?
    var servingMilliliters: Double?
    /// Other named serving sizes.
    var servingSizes: [ServingSize] = []
    /// Label values in canonical units (energy in kcal).
    var nutrients = NutrientValues()
    var isFavorite = false
    /// The food's favourite flag when the form opened (`nil` for a new
    /// food). Save keeps a change made elsewhere meanwhile unless the user
    /// changed the toggle (`FavoriteRule`).
    private(set) var isFavoriteWhenOpened: Bool?
    /// The reference food this food was copied from. Read-only: the form
    /// shows it as the Source row, and `apply(to:)` never changes it.
    private(set) var referenceID: String?
    /// The product barcode (GTIN-14), for a food saved from a barcode scan
    /// or a scan's draft, or one added in Edit Food. The form shows it as the
    /// Barcode row, and `apply(to:)` never changes it (pending scans set it,
    /// and Edit Food's save calls `BarcodeFoodStore.keep`).
    var barcode: String?

    init() {}

    init(name: String, brand: String? = nil, labelBasis: LabelBasis, servingSizes: [ServingSize] = [], nutrients: NutrientValues) {
        self.name = name
        self.brand = brand ?? ""
        self.servingSizes = servingSizes
        self.nutrients = nutrients
        setBasis(labelBasis)
    }

    init(food: Food) {
        self.init(name: food.name, brand: food.brand, labelBasis: food.labelBasis, servingSizes: food.servingSizes, nutrients: food.nutrients)
        notes = food.notes ?? ""
        isFavorite = food.isFavorite
        isFavoriteWhenOpened = food.isFavorite
        referenceID = food.referenceID
        barcode = food.barcode
    }

    var labelBasis: LabelBasis {
        switch basisKind {
        case .serving:
            .serving(ServingSize(name: servingName.trimmed, grams: servingGrams, milliliters: servingMilliliters, kind: .serving))
        case .per100Grams:
            .per100Grams
        case .per100Milliliters:
            .per100Milliliters
        }
    }

    var isValid: Bool {
        !name.trimmed.isEmpty && (basisKind != .serving || !servingName.trimmed.isEmpty)
    }

    func makeFood() -> Food {
        let food = Food(name: name.trimmed)
        apply(to: food)
        return food
    }

    /// Other serving sizes that have a name; blank rows are dropped on save.
    var namedServingSizes: [ServingSize] { servingSizes.filter { !$0.name.trimmed.isEmpty } }

    /// The draft as the duplicate matcher sees it. A scan's barcode puts a
    /// food that has it first.
    var matchDescription: FoodMatchDescription {
        FoodMatchDescription(
            name: name.trimmed,
            brand: brand.trimmed.isEmpty ? nil : brand.trimmed,
            labelBasis: labelBasis,
            servingSizes: namedServingSizes,
            nutrients: nutrients,
            barcode: barcode
        )
    }

    func apply(to food: Food) {
        food.name = name.trimmed
        food.brand = brand.trimmed.isEmpty ? nil : brand.trimmed
        food.notes = notes.trimmed.isEmpty ? nil : notes.trimmed
        food.labelBasis = labelBasis
        food.servingSizes = namedServingSizes
        food.nutrients = nutrients
        food.isFavorite = FavoriteRule.savedValue(form: isFavorite, whenOpened: isFavoriteWhenOpened, current: food.isFavorite)
        food.modifiedAt = .now
    }

    private mutating func setBasis(_ basis: LabelBasis) {
        switch basis {
        case .serving(let serving):
            basisKind = .serving
            servingName = serving.name
            servingGrams = serving.grams
            servingMilliliters = serving.milliliters
        case .per100Grams:
            basisKind = .per100Grams
        case .per100Milliliters:
            basisKind = .per100Milliliters
        }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
