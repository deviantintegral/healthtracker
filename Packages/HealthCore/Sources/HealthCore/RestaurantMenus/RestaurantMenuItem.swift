import Foundation

/// One item of a restaurant's menu, with the values the restaurant states for
/// its serving.
public struct RestaurantMenuItem: Hashable, Sendable {
    /// Identifies the item within its menu; see `makeKey(name:servingText:)`.
    public var key: String
    public var name: String
    /// The heading the item is listed under.
    public var section: String?
    /// The serving as printed, with its unit, such as "219 g".
    public var servingText: String?
    public var servingGrams: Double?
    public var servingMilliliters: Double?
    /// Amounts in each nutrient's own unit (`Nutrient.unit`). A missing
    /// nutrient means "unknown", not zero.
    public var nutrients: [Nutrient: Double]

    /// - Parameter key: nil computes it from the name and serving text.
    public init(
        key: String? = nil,
        name: String,
        section: String? = nil,
        servingText: String? = nil,
        servingGrams: Double? = nil,
        servingMilliliters: Double? = nil,
        nutrients: [Nutrient: Double] = [:]
    ) {
        self.key = key ?? Self.makeKey(name: name, servingText: servingText)
        self.name = name
        self.section = section
        self.servingText = servingText
        self.servingGrams = servingGrams
        self.servingMilliliters = servingMilliliters
        self.nutrients = nutrients
    }

    /// The name and serving text lower-cased, diacritics kept, runs of
    /// whitespace collapsed to one space, joined with "|". Composed Unicode,
    /// so a stored key matches whichever form the source used.
    public static func makeKey(name: String, servingText: String?) -> String {
        [name, servingText ?? ""]
            .map { part in
                part.lowercased().precomposedStringWithCanonicalMapping
                    .split(whereSeparator: \.isWhitespace)
                    .joined(separator: " ")
            }
            .joined(separator: "|")
    }
}

extension RestaurantMenuItem: Codable {
    private enum CodingKeys: String, CodingKey {
        case key, name, section, servingText, servingGrams, servingMilliliters, nutrients
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decode(String.self, forKey: .key)
        name = try container.decode(String.self, forKey: .name)
        section = try container.decodeIfPresent(String.self, forKey: .section)
        servingText = try container.decodeIfPresent(String.self, forKey: .servingText)
        servingGrams = try container.decodeIfPresent(Double.self, forKey: .servingGrams)
        servingMilliliters = try container.decodeIfPresent(Double.self, forKey: .servingMilliliters)
        // `NutrientValues` writes an object keyed by raw value and drops
        // keys it doesn't know, as for stored foods.
        nutrients = try container.decode(NutrientValues.self, forKey: .nutrients).amounts
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(key, forKey: .key)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(section, forKey: .section)
        try container.encodeIfPresent(servingText, forKey: .servingText)
        try container.encodeIfPresent(servingGrams, forKey: .servingGrams)
        try container.encodeIfPresent(servingMilliliters, forKey: .servingMilliliters)
        try container.encode(NutrientValues(nutrients), forKey: .nutrients)
    }
}
