/// A national food composition database that reference foods come from.
public enum ReferenceSource: String, Codable, CaseIterable, Sendable {
    /// Canadian Nutrient File, Health Canada.
    case cnf
    /// USDA FoodData Central.
    case fdc
    /// UK Composition of Foods Integrated Dataset (McCance and Widdowson's).
    case cofid

    /// The order sources are listed in when the user's region has none of
    /// its own.
    public static let defaultOrder: [ReferenceSource] = [.fdc, .cnf, .cofid]

    /// The sources in search order for a region (an ISO 3166 code such as
    /// "CA"): the region's own source first, then the default order.
    public static func ranking(forRegion region: String?) -> [ReferenceSource] {
        let own: ReferenceSource? = switch region?.uppercased() {
        case "CA": .cnf
        case "US": .fdc
        // The UK and the Crown Dependencies.
        case "GB", "GG", "JE", "IM": .cofid
        default: nil
        }
        guard let own else { return defaultOrder }
        return [own] + defaultOrder.filter { $0 != own }
    }
}

/// One dataset within a source. USDA publishes three that overlap, so a
/// reference food records which one it came from.
public enum ReferenceDataset: String, Codable, CaseIterable, Sendable {
    case cnf
    case fdcFoundation
    case fdcSRLegacy
    /// FNDDS, USDA's survey foods: food as eaten, such as mixed dishes.
    case fdcSurvey
    case cofid

    public var source: ReferenceSource {
        switch self {
        case .cnf: .cnf
        case .fdcFoundation, .fdcSRLegacy, .fdcSurvey: .fdc
        case .cofid: .cofid
        }
    }

    /// What its foods' IDs start with: the source's name, except for FNDDS.
    /// FNDDS foods are identified by their food code (`fndds:27146350`),
    /// which stays the same across releases, unlike their FDC IDs.
    public var idPrefix: String {
        self == .fdcSurvey ? "fndds" : source.rawValue
    }

    /// Whether search places it after its source's other datasets, among
    /// matches of the same quality. FNDDS describes food as eaten and
    /// repeats many staples ("Rice, brown, cooked, fat added"); it adds
    /// dishes without pushing USDA's ingredients out of the list.
    var searchesAfterItsSource: Bool { self == .fdcSurvey }

    /// Whether search also matches its foods' groups, after their names.
    /// FNDDS's groups are What We Eat in America categories that name the
    /// dish ("Stir-fry and soy-based sauce mixtures", "Burgers"). CoFID's
    /// are codes, and the others' ("Poultry Products") would only add noise.
    var searchesGroup: Bool { self == .fdcSurvey }

    /// A short English tag, for the generator's counts. The app shows
    /// its own localized tags.
    public var tag: String {
        switch self {
        case .cnf: "Canada"
        case .fdcFoundation: "USDA Foundation"
        case .fdcSRLegacy: "USDA SR Legacy"
        case .fdcSurvey: "USDA Survey"
        case .cofid: "UK"
        }
    }
}

/// A food from a national food composition database, bundled with
/// the app. Read-only: using one copies it into an ordinary `Food` that
/// keeps its `id` as its reference ID.
///
/// Values are per 100 g, exactly as the source publishes them. A nutrient
/// the source doesn't report is unknown, never zero.
public struct ReferenceFood: Identifiable, Hashable, Sendable {
    /// Stable across catalogue updates: the dataset's prefix and the
    /// source's own code, such as `cnf:1696`, `fdc:171688`, `fndds:27146350`
    /// or `cofid:14-319`.
    public var id: String
    public var dataset: ReferenceDataset
    /// The English name as published.
    public var name: String
    /// The source's food group, as published.
    public var group: String
    /// Per 100 g.
    public var nutrients: NutrientValues
    /// Household measures with their gram weights, such as "1 medium" with
    /// 182 g, and a volume when the name is only a volume ("250 ml" with
    /// 257.819 g and 250 ml). Empty when the source has none; grams always
    /// work.
    public var portions: [ServingSize]

    public init(id: String, dataset: ReferenceDataset, name: String, group: String, nutrients: NutrientValues, portions: [ServingSize] = []) {
        self.id = id
        self.dataset = dataset
        self.name = name
        self.group = group
        self.nutrients = nutrients
        self.portions = portions
    }

    public var source: ReferenceSource { dataset.source }

    /// Every reference food's values are per 100 g.
    public var labelBasis: LabelBasis { .per100Grams }

    /// The source's own code, without the prefix: "1696" for `cnf:1696`.
    public var sourceCode: String { Self.sourceCode(ofID: id) }

    /// Whether the carbohydrate value leaves out fibre. CoFID publishes
    /// available carbohydrate; North American totals include fibre.
    public var carbohydrateExcludesFibre: Bool { source == .cofid }

    public static func sourceCode(ofID id: String) -> String {
        guard let colon = id.firstIndex(of: ":") else { return id }
        return String(id[id.index(after: colon)...])
    }

    /// The source a reference ID belongs to, from its prefix.
    public static func source(ofID id: String) -> ReferenceSource? {
        guard let colon = id.firstIndex(of: ":") else { return nil }
        let prefix = id[..<colon]
        return ReferenceDataset.allCases.first { $0.idPrefix == prefix }?.source
    }

    public static func == (lhs: ReferenceFood, rhs: ReferenceFood) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension ReferenceFood: Codable {
    // Short keys keep the bundled catalogue small.
    private enum CodingKeys: String, CodingKey {
        case id = "i"
        case dataset = "d"
        case name = "n"
        case group = "g"
        case nutrients = "v"
        case portions = "p"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        dataset = try container.decode(ReferenceDataset.self, forKey: .dataset)
        name = try container.decode(String.self, forKey: .name)
        group = try container.decode(String.self, forKey: .group)
        nutrients = try container.decode(NutrientValues.self, forKey: .nutrients)
        portions = try container.decodeIfPresent([Portion].self, forKey: .portions)?.map(\.serving) ?? []
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(dataset, forKey: .dataset)
        try container.encode(name, forKey: .name)
        try container.encode(group, forKey: .group)
        try container.encode(nutrients, forKey: .nutrients)
        if !portions.isEmpty {
            try container.encode(portions.map(Portion.init), forKey: .portions)
        }
    }

    /// A portion as a two-element array, `["1 medium", 182]`, or with its
    /// volume as a third element: `["250 ml", 257.819, 250]`.
    private struct Portion: Codable {
        var serving: ServingSize

        init(_ serving: ServingSize) { self.serving = serving }

        init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            let name = try container.decode(String.self)
            let grams = try container.decode(Double.self)
            let milliliters = container.isAtEnd ? nil : try container.decode(Double.self)
            serving = ServingSize(name: name, grams: grams, milliliters: milliliters)
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.unkeyedContainer()
            try container.encode(serving.name)
            try container.encode(serving.grams ?? 0)
            if let milliliters = serving.milliliters {
                try container.encode(milliliters)
            }
        }
    }
}

/// Where a source's data came from and how it must be credited. Stored in
/// the catalogue's header, so the in-app credits always match the shipped
/// data.
public struct ReferenceSourceInfo: Codable, Hashable, Sendable, Identifiable {
    /// A file the generator downloaded, pinned by its hash.
    public struct File: Codable, Hashable, Sendable {
        public var dataset: ReferenceDataset
        /// The release, such as "October 2026".
        public var version: String
        public var url: String
        public var sha256: String

        public init(dataset: ReferenceDataset, version: String, url: String, sha256: String) {
            self.dataset = dataset
            self.version = version
            self.url = url
            self.sha256 = sha256
        }
    }

    public var id: ReferenceSource
    /// "Canadian Nutrient File".
    public var name: String
    /// "Health Canada".
    public var publisher: String
    /// The release shown in credits, such as "2026".
    public var version: String
    public var homepage: String
    /// The citation the publisher asks for.
    public var citation: String
    public var licenceName: String
    public var licenceURL: String
    /// The licence's attribution statement.
    public var attribution: String
    /// That the app isn't endorsed by, or an official version from, the
    /// publisher.
    public var endorsement: String
    /// Any further terms to show, such as "reference only, not medical
    /// advice".
    public var terms: String?
    public var files: [File]

    public init(
        id: ReferenceSource, name: String, publisher: String, version: String, homepage: String, citation: String,
        licenceName: String, licenceURL: String, attribution: String, endorsement: String, terms: String? = nil, files: [File]
    ) {
        self.id = id
        self.name = name
        self.publisher = publisher
        self.version = version
        self.homepage = homepage
        self.citation = citation
        self.licenceName = licenceName
        self.licenceURL = licenceURL
        self.attribution = attribution
        self.endorsement = endorsement
        self.terms = terms
        self.files = files
    }
}

/// The bundled catalogue file: a header crediting each source, then the
/// foods sorted by ID.
public struct ReferenceCatalogueFile: Codable, Sendable {
    public var formatVersion: Int
    public var sources: [ReferenceSourceInfo]
    public var foods: [ReferenceFood]

    public init(formatVersion: Int = 1, sources: [ReferenceSourceInfo], foods: [ReferenceFood]) {
        self.formatVersion = formatVersion
        self.sources = sources
        self.foods = foods
    }
}
