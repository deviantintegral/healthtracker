import Foundation

/// A calories-only entry: an optional name, the energy of one serving, how
/// many servings were eaten, and optionally protein, carbohydrate and fat per
/// serving. It is what the Quick Calories form and Siri build, and it makes
/// what the entry stores: a per-serving label with no weight (so the daily
/// totals scale it like any label) and an amount in servings of it.
///
/// Energy is always kilocalories; the app converts kJ before building one.
///
/// `Codable` for the Apple Watch's log request (`WatchLogRequest`), which
/// carries one to the iPhone. It isn't stored anywhere as JSON.
public struct QuickCalories: Codable, Hashable, Sendable {
    /// The name an entry gets when none was given.
    public static let defaultName = "Quick Calories"
    /// The serving's name when none was given.
    public static let defaultServingName = "serving"
    /// Energy per serving must be below this.
    public static let maximumEnergyKilocalories = 10_000.0
    /// Servings may be at most this.
    public static let maximumServings = 100.0

    public var name: String?
    /// Per serving.
    public var energyKilocalories: Double
    public var servings: Double
    /// Per serving.
    public var proteinGrams: Double?
    public var carbohydrateGrams: Double?
    public var fatGrams: Double?
    public var servingName: String

    public init(
        name: String? = nil,
        energyKilocalories: Double,
        servings: Double = 1,
        servingName: String = QuickCalories.defaultServingName,
        proteinGrams: Double? = nil,
        carbohydrateGrams: Double? = nil,
        fatGrams: Double? = nil
    ) {
        self.name = name
        self.energyKilocalories = energyKilocalories
        self.servings = servings
        self.servingName = servingName
        self.proteinGrams = proteinGrams
        self.carbohydrateGrams = carbohydrateGrams
        self.fatGrams = fatGrams
    }

    /// Whether it can be logged: energy above 0 and below 10,000 per
    /// serving, servings above 0 and at most 100, macros not negative, and
    /// every number finite.
    public var isValid: Bool {
        guard energyKilocalories.isFinite, energyKilocalories > 0, energyKilocalories < Self.maximumEnergyKilocalories else { return false }
        guard servings.isFinite, servings > 0, servings <= Self.maximumServings else { return false }
        return [proteinGrams, carbohydrateGrams, fatGrams].allSatisfy { macro in
            guard let macro else { return true }
            return macro.isFinite && macro >= 0
        }
    }

    /// The entry's name: the trimmed name, else "Quick Calories".
    public var displayName: String {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultName : trimmed
    }

    /// The serving's name, "serving" when blank.
    var resolvedServingName: String {
        let trimmed = servingName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultServingName : trimmed
    }

    /// One serving, with no weight or volume.
    public var labelBasis: LabelBasis {
        .serving(ServingSize(name: resolvedServingName))
    }

    /// A quick entry has no other serving sizes.
    public var servingSizes: [ServingSize] { [] }

    /// Energy, and the macros that were given, per serving.
    public var labelNutrients: NutrientValues {
        var values = NutrientValues([.energy: energyKilocalories])
        values[.protein] = proteinGrams
        values[.totalCarbohydrate] = carbohydrateGrams
        values[.totalFat] = fatGrams
        return values
    }

    public var amount: EntryAmount {
        .servings(servings, servingName: resolvedServingName)
    }

    /// The serving's name for this many servings: "slice" for one,
    /// "slices" otherwise. Lists show "2 slices", not "2 × slice".
    public var servingNameForCount: String {
        servings == 1 ? resolvedServingName : SiriAnswers.pluralized(resolvedServingName)
    }

    public var totalKilocalories: Double {
        energyKilocalories * servings
    }

    /// Reads a quick entry back from what an entry stores, for editing.
    /// `nil` unless the label is one serving with no weight or volume,
    /// the amount is servings of it, and the label states energy. The
    /// default name reads back as no name, so the form shows its placeholder.
    public init?(name: String?, basis: LabelBasis, amount: EntryAmount, labelNutrients: NutrientValues) {
        guard case .serving(let serving) = basis, serving.grams == nil, serving.milliliters == nil,
              case .servings(let count, let servingName) = amount, servingName == serving.name,
              let energy = labelNutrients[.energy]
        else { return nil }
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(
            name: trimmed == Self.defaultName || trimmed?.isEmpty == true ? nil : trimmed,
            energyKilocalories: energy,
            servings: count,
            servingName: serving.name,
            proteinGrams: labelNutrients[.protein],
            carbohydrateGrams: labelNutrients[.totalCarbohydrate],
            fatGrams: labelNutrients[.totalFat]
        )
    }
}
