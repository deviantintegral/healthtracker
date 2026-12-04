/// A nutrition label as a model read it, before any interpretation: names,
/// numbers and units are kept as the label printed them. The LabelScanning
/// package fills this in; `LabelNormalizer` turns it into app values.
public struct ScannedLabel: Codable, Hashable, Sendable {
    /// One row of the nutrition table, for example "Lipides", "1,5", "g".
    public struct NutrientRow: Codable, Hashable, Sendable {
        public var name: String
        public var amount: String
        public var unit: String

        public init(name: String, amount: String, unit: String) {
            self.name = name
            self.amount = amount
            self.unit = unit
        }
    }

    public var name: String?
    public var brand: String?
    /// The package size, for example "1 kg" or "340 mL".
    public var netQuantity: String?
    /// What the values refer to, for example "Per 2/3 cup (55 g)" or "per 100 g".
    public var basis: String?
    /// Other serving sizes the label lists, for example "1 biscuit (12 g)".
    public var otherServings: [String]
    public var nutrients: [NutrientRow]
    /// Fields the model wasn't sure about, by `LabelField` key ("energy",
    /// "totalFat", "name", "servingWeight", …).
    public var uncertainFields: [String]

    public init(
        name: String? = nil,
        brand: String? = nil,
        netQuantity: String? = nil,
        basis: String? = nil,
        otherServings: [String] = [],
        nutrients: [NutrientRow] = [],
        uncertainFields: [String] = []
    ) {
        self.name = name
        self.brand = brand
        self.netQuantity = netQuantity
        self.basis = basis
        self.otherServings = otherServings
        self.nutrients = nutrients
        self.uncertainFields = uncertainFields
    }
}
