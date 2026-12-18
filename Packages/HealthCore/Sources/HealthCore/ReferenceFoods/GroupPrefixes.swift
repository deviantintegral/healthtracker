import Foundation

/// Group names some sources put before the food's own name ("Grains, rice,
/// white, long-grain, cooked"; "Beverages, tea, black, brewed").
/// `ReferenceCatalogue.search` also ranks such a row by the name after its
/// group, so it ranks like "Rice, white, …" instead of below every dish
/// that names rice first. This only reorders results: it never changes a
/// name or any data.
public enum GroupPrefixes {
    /// Each source's group names, as `key(for:)` writes them. A name is
    /// listed only when what follows it names the food by itself: not
    /// "Candies" (brands and "milk chocolate" follow), "Fast foods" or
    /// "Babyfood" (dishes), "Soup", "Cereal" or "Beans" (the food itself),
    /// or CNF's "Juice drink" and "Drink" (a flavour follows: "orange").
    /// CoFID's "Sweets" are confectionery, so only CNF's is listed.
    /// `BundledCatalogueTests` checks every name is still in use.
    public static let bySource: [ReferenceSource: Set<String>] = [
        .cnf: [
            "grains", "sweets", "spices", "nuts", "seeds", "fish", "mollusks", "crustaceans",
            "game meat", "deli meat", "snacks", "alcohol", "leavening agent",
        ],
        .fdc: [
            "spices", "nuts", "seeds", "fish", "mollusks", "crustaceans",
            "game meat", "snacks", "beverages", "alcoholic beverage", "leavening agents",
        ],
    ]

    /// The lookup key for a name's first comma segment: its normalised
    /// words, joined by spaces ("Deli-meat" is "deli meat").
    public static func key(for segment: String) -> String {
        SearchText.words(in: segment).joined(separator: " ")
    }
}
