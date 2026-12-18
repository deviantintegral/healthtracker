import Foundation

/// The forms of common staples that people mean when they search for them
/// ("milk" means fluid milk, not condensed or powdered), and the words that
/// mark a processed form. `ReferenceCatalogue.search` uses both. This only
/// reorders results: it lists reference IDs and never changes data.
public enum EverydayForms {
    /// One staple: the whole queries that bring it up and its everyday
    /// forms, best first within each source. Search shows only forms the
    /// query matches, so a query is listed only if it matches all of them
    /// ("oat" does; "eggs" doesn't match CNF's "Egg, …").
    /// `BundledCatalogueTests` checks every ID exists and matches every
    /// query.
    public struct Staple: Sendable {
        public var queries: [String]
        public var ids: [String]

        public init(queries: [String], ids: [String]) {
            self.queries = queries
            self.ids = ids
        }
    }

    // USDA rows are SR Legacy where Foundation has the same food: SR Legacy
    // has every nutrient and household portions ("1 cup", "1 large").
    public static let staples: [Staple] = [
        // Fluid milk: 2%, 1%, whole, skim (CoFID: semi-skimmed, whole, skimmed).
        Staple(queries: ["milk"], ids: [
            "cnf:61", "cnf:63", "cnf:113", "cnf:114",
            "fdc:171267", "fdc:170872", "fdc:171265", "fdc:171269",
            "cofid:12-313", "cofid:12-596", "cofid:12-307",
        ]),
        // Whole egg, raw, then hard-boiled.
        Staple(queries: ["egg"], ids: [
            "cnf:125", "cnf:130",
            "fdc:171287", "fdc:173424",
            "cofid:12-937", "cofid:12-940",
        ]),
        // Salted (CNF's "regular"), then unsalted.
        Staple(queries: ["butter"], ids: [
            "cnf:118", "cnf:92",
            "fdc:173410", "fdc:173430",
            "cofid:17-685", "cofid:17-661",
        ]),
        // White long-grain rice, cooked, then dry.
        Staple(queries: ["rice"], ids: [
            "cnf:4523", "cnf:4471",
            "fdc:168878", "fdc:168877",
            "cofid:11-862", "cofid:11-861",
        ]),
        // Dry rolled oats.
        Staple(queries: ["oats", "oat"], ids: [
            "cnf:4421",
            "fdc:173904",
            "cofid:11-788",
        ]),
        // Cheddar, the most common cheese in all three sources.
        Staple(queries: ["cheese"], ids: [
            "cnf:7737", "cnf:119",
            "fdc:173414",
            "cofid:12-346",
        ]),
        // Skinless breast meat, raw, then roasted (CoFID: light meat, grilled breast).
        Staple(queries: ["chicken"], ids: [
            "cnf:841", "cnf:842",
            "fdc:171077", "fdc:171477",
            "cofid:18-290", "cofid:18-323",
        ]),
        // White, then whole wheat (wholemeal).
        Staple(queries: ["bread"], ids: [
            "cnf:4066", "cnf:4067",
            "fdc:174924", "fdc:172688",
            "cofid:11-1145", "cofid:11-981",
        ]),
        // Plain yogurt: CNF's 2-3.9%, low fat, fat free; USDA's whole milk,
        // low fat, Greek; CoFID's whole milk, low fat, Greek style.
        Staple(queries: ["yogurt"], ids: [
            "cnf:6961", "cnf:6954", "cnf:6948",
            "fdc:171284", "fdc:170886", "fdc:171304",
            "cofid:12-184", "cofid:12-379", "cofid:12-555",
        ]),
        // Flesh and skin, raw, then baked (CoFID: old potatoes).
        Staple(queries: ["potato"], ids: [
            "cnf:2505", "cnf:2478",
            "fdc:170026", "fdc:170093",
            "cofid:13-489", "cofid:13-491",
        ]),
        // Raw, with skin.
        Staple(queries: ["apple"], ids: [
            "cnf:1696",
            "fdc:171688",
            "cofid:14-319",
        ]),
        Staple(queries: ["banana"], ids: [
            "cnf:1704",
            "fdc:173944",
            "cofid:14-318",
        ]),
        // Brewed coffee.
        Staple(queries: ["coffee"], ids: [
            "cnf:2873",
            "fdc:171890",
            "cofid:17-833",
        ]),
        // Brewed black tea.
        Staple(queries: ["tea"], ids: [
            "cnf:2909",
            "fdc:173227",
            "cofid:17-165",
        ]),
        // Chilled (from concentrate), then fresh.
        Staple(queries: ["orange juice"], ids: [
            "cnf:1620", "cnf:1619",
            "fdc:169100", "fdc:169098",
            "cofid:14-329", "cofid:14-369",
        ]),
        // White granulated sugar.
        Staple(queries: ["sugar"], ids: [
            "cnf:4318",
            "fdc:169655",
            "cofid:17-063",
        ]),
        // White all-purpose (plain) wheat flour.
        Staple(queries: ["flour"], ids: [
            "cnf:6642", "cnf:4501",
            "fdc:168894",
            "cofid:11-886",
        ]),
        // Yellow cornmeal, degermed, then whole grain. CNF's name is
        // "Grains, cornmeal (yellow), …", which no ranking rule puts first.
        Staple(queries: ["cornmeal"], ids: [
            "cnf:4470", "cnf:4418",
            "fdc:168867", "fdc:169697",
            "cofid:11-011",
        ]),
    ]

    /// Each staple's IDs keyed by its queries, normalised as search
    /// normalises them ("orange juice").
    public static let byQuery: [String: [String]] = Dictionary(
        staples.flatMap { staple in staple.queries.map { (key(for: $0), staple.ids) } },
        uniquingKeysWith: { first, _ in first }
    )

    /// The lookup key for a query: its normalised words, joined by spaces.
    public static func key(for query: String) -> String {
        SearchText.words(in: query).joined(separator: " ")
    }

    /// Words that mark a processed or unusual form, matched as whole words.
    /// A name with one sorts after plain names of the same match, unless a
    /// query word starts it.
    /// Not "canned" or "frozen": canned tuna and frozen peas are everyday.
    public static let processedWords: Set<String> = [
        "condensed", "evaporated", "dry", "dried", "powder", "powdered", "dehydrated",
        "concentrate", "concentrated", "infant", "formula", "syrup", "imitation", "mix", "instant",
    ]
}
