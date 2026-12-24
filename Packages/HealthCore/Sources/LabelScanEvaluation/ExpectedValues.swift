import Foundation

/// A product's hand-entered label values (`expected.json`).
public struct ExpectedValues: Decodable, Equatable, Sendable {
    public enum Status: String, Decodable, Sendable { case draft, verified }
    public enum Basis: String, Decodable, Sendable { case serving, per100Grams, per100Milliliters }

    public var status: Status
    public var name: String
    public var brand: String?
    public var basis: Basis
    public var servingGrams: Double?
    public var servingMilliliters: Double?
    /// Canonical units, keyed by `Nutrient` raw value.
    public var nutrients: [String: Double]

    public init(
        status: Status, name: String, brand: String? = nil, basis: Basis,
        servingGrams: Double? = nil, servingMilliliters: Double? = nil, nutrients: [String: Double]
    ) {
        self.status = status
        self.name = name
        self.brand = brand
        self.basis = basis
        self.servingGrams = servingGrams
        self.servingMilliliters = servingMilliliters
        self.nutrients = nutrients
    }

    /// Reads `expected.json` in a product's fixture folder.
    public static func load(_ product: URL) throws -> ExpectedValues {
        try JSONDecoder().decode(ExpectedValues.self, from: Data(contentsOf: product.appending(path: "expected.json")))
    }
}
