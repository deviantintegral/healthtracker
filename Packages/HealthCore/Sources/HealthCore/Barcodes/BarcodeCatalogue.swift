import Foundation

/// A packaged product from a bundled barcode file. Read-only: scanning its
/// barcode copies it into an ordinary `Food` that keeps the barcode.
///
/// Values are per 100 g or per 100 ml, as the source publishes them. A
/// nutrient the source doesn't report is unknown, never zero.
public struct BarcodeProduct: Equatable, Sendable {
    public var gtin: GTIN
    /// The product name as published.
    public var name: String
    public var brand: String?
    /// `.per100Grams` or `.per100Milliliters`.
    public var labelBasis: LabelBasis
    public var nutrients: NutrientValues
    /// The label's serving, such as "1 cup (30 g)" with its grams (or
    /// millilitres, for a per-100 ml product).
    public var serving: ServingSize?
    /// The whole package, such as "340 mL".
    public var package: ServingSize?

    public init(
        gtin: GTIN, name: String, brand: String? = nil, labelBasis: LabelBasis, nutrients: NutrientValues,
        serving: ServingSize? = nil, package: ServingSize? = nil
    ) {
        self.gtin = gtin
        self.name = name
        self.brand = brand
        self.labelBasis = labelBasis
        self.nutrients = nutrients
        self.serving = serving
        self.package = package
    }

    /// The named serving sizes a new `Food` gets: the label's serving,
    /// then the package.
    public var servingSizes: [ServingSize] {
        [serving, package].compactMap { $0 }
    }

    public var matchDescription: FoodMatchDescription {
        FoodMatchDescription(name: name, brand: brand, labelBasis: labelBasis, servingSizes: servingSizes, nutrients: nutrients)
    }
}

extension BarcodeProduct: Codable {
    // Short keys keep the bundled files small. `c` comes first in every
    // line, which `BarcodeCatalogue` relies on to search without decoding.
    enum CodingKeys: String, CodingKey {
        case gtin = "c"
        case name = "n"
        case brand = "b"
        case unit = "u"
        case nutrients = "v"
        case serving = "s"
        case package = "q"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        gtin = try container.decode(GTIN.self, forKey: .gtin)
        name = try container.decode(String.self, forKey: .name)
        brand = try container.decodeIfPresent(String.self, forKey: .brand)
        let unit = try container.decode(String.self, forKey: .unit)
        let isVolume = unit == "ml"
        labelBasis = isVolume ? .per100Milliliters : .per100Grams
        nutrients = try container.decode(NutrientValues.self, forKey: .nutrients)
        serving = try container.decodeIfPresent(Amount.self, forKey: .serving)?.serving(isVolume: isVolume)
        package = try container.decodeIfPresent(Amount.self, forKey: .package)?.serving(isVolume: isVolume)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(gtin, forKey: .gtin)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(brand, forKey: .brand)
        try container.encode(Self.unit(of: labelBasis), forKey: .unit)
        try container.encode(nutrients, forKey: .nutrients)
        try container.encodeIfPresent(serving.map(Amount.init), forKey: .serving)
        try container.encodeIfPresent(package.map(Amount.init), forKey: .package)
    }

    /// "ml" for a per-100 ml product, otherwise "g".
    public static func unit(of basis: LabelBasis) -> String {
        basis == .per100Milliliters ? "ml" : "g"
    }

    /// A serving as a two-element array: `["1 cup (250 ml)", 250]`, in
    /// grams or millilitres to match the product's basis.
    struct Amount: Codable {
        var name: String
        var amount: Double

        init(_ serving: ServingSize) {
            name = serving.name
            amount = serving.grams ?? serving.milliliters ?? 0
        }

        init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            name = try container.decode(String.self)
            amount = try container.decode(Double.self)
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.unkeyedContainer()
            try container.encode(name)
            try container.encode(amount)
        }

        func serving(isVolume: Bool) -> ServingSize {
            isVolume ? ServingSize(name: name, milliliters: amount) : ServingSize(name: name, grams: amount)
        }
    }
}

/// Where a barcode file's data came from and how it must be credited. Kept
/// in the file's header, so the in-app credits always match the shipped
/// data.
public struct BarcodeSourceInfo: Codable, Hashable, Sendable, Identifiable {
    /// A file the generator downloaded, pinned by its hash.
    public struct File: Codable, Hashable, Sendable {
        /// The snapshot, such as "2026-12-04".
        public var version: String
        public var url: String
        public var sha256: String

        public init(version: String, url: String, sha256: String) {
            self.version = version
            self.url = url
            self.sha256 = sha256
        }
    }

    /// A stable identifier, such as "openFoodFacts".
    public var id: String
    public var name: String
    public var publisher: String
    /// The release shown in credits.
    public var version: String
    public var homepage: String
    public var licenceName: String
    public var licenceURL: String
    /// The licence for the database's contents, when it differs from the
    /// database's own (Open Food Facts: Database Contents Licence).
    public var contentsLicenceName: String?
    public var contentsLicenceURL: String?
    /// The attribution statement.
    public var attribution: String
    /// That the app isn't endorsed by the publisher.
    public var endorsement: String
    /// Any further terms to show.
    public var terms: String?
    public var files: [File]

    public init(
        id: String, name: String, publisher: String, version: String, homepage: String,
        licenceName: String, licenceURL: String, contentsLicenceName: String? = nil, contentsLicenceURL: String? = nil,
        attribution: String, endorsement: String, terms: String? = nil, files: [File]
    ) {
        self.id = id
        self.name = name
        self.publisher = publisher
        self.version = version
        self.homepage = homepage
        self.licenceName = licenceName
        self.licenceURL = licenceURL
        self.contentsLicenceName = contentsLicenceName
        self.contentsLicenceURL = contentsLicenceURL
        self.attribution = attribution
        self.endorsement = endorsement
        self.terms = terms
        self.files = files
    }
}

/// The first line of a barcode file.
public struct BarcodeFileHeader: Codable, Hashable, Sendable {
    public var formatVersion: Int
    /// The ISO 3166 region the file's products are sold in, such as "CA".
    public var region: String
    public var source: BarcodeSourceInfo
    /// How many product lines follow.
    public var count: Int

    public init(formatVersion: Int = 1, region: String, source: BarcodeSourceInfo, count: Int) {
        self.formatVersion = formatVersion
        self.region = region
        self.source = source
        self.count = count
    }
}

public enum BarcodeCatalogueError: Error, Equatable {
    case missingHeader
    case unsupportedFormat(Int)
    case countMismatch(expected: Int, found: Int)
}

/// One bundled barcode file: a JSON Lines file whose first line is a
/// `BarcodeFileHeader` and whose other lines are `BarcodeProduct`s sorted
/// by GTIN.
///
/// Loading only finds where each line starts. A lookup binary-searches
/// the lines by the GTIN at the start of each (`{"c":"…"`) and decodes just
/// the line that matches, so the file is never decoded as a whole.
public final class BarcodeCatalogue: Sendable {
    public static let formatVersion = 1
    /// Every product line starts with this, then the 14 digits.
    static let linePrefix = Array(#"{"c":""#.utf8)

    public let header: BarcodeFileHeader
    private let data: Data
    /// The offset of each product line.
    private let lineStarts: [Int]

    public var region: String { header.region }
    public var source: BarcodeSourceInfo { header.source }
    public var count: Int { lineStarts.count }

    public init(data: Data) throws {
        var starts: [Int] = []
        var headerEnd: Int?
        data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var lineStart = 0
            for index in 0..<bytes.count where bytes[index] == 0x0A {
                if headerEnd == nil {
                    headerEnd = index
                } else if index > lineStart {
                    starts.append(lineStart)
                }
                lineStart = index + 1
            }
            if headerEnd == nil {
                headerEnd = bytes.count
            } else if lineStart < bytes.count {
                starts.append(lineStart)
            }
        }
        guard let headerEnd, headerEnd > 0 else { throw BarcodeCatalogueError.missingHeader }
        let header = try JSONDecoder().decode(BarcodeFileHeader.self, from: data.subdata(in: data.startIndex..<data.startIndex + headerEnd))
        guard header.formatVersion == Self.formatVersion else { throw BarcodeCatalogueError.unsupportedFormat(header.formatVersion) }
        guard header.count == starts.count else { throw BarcodeCatalogueError.countMismatch(expected: header.count, found: starts.count) }
        self.header = header
        self.data = data
        self.lineStarts = starts
    }

    /// The product with this barcode, or `nil` when the file hasn't got it.
    public func product(for gtin: GTIN) -> BarcodeProduct? {
        let target = Array(gtin.digits.utf8)
        let prefixLength = Self.linePrefix.count
        return data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> BarcodeProduct? in
            var low = 0
            var high = lineStarts.count - 1
            while low <= high {
                let middle = (low + high) / 2
                let start = lineStarts[middle] + prefixLength
                guard start + 14 <= bytes.count else { return nil }
                var order = 0
                for offset in 0..<14 where order == 0 {
                    let byte = bytes[start + offset]
                    if byte != target[offset] { order = byte < target[offset] ? -1 : 1 }
                }
                if order == 0 {
                    return decodeLine(at: middle)
                } else if order < 0 {
                    low = middle + 1
                } else {
                    high = middle - 1
                }
            }
            return nil
        }
    }

    /// Every product, decoded. For tests and the generator's checks; the
    /// app uses `product(for:)`.
    public func allProducts() -> [BarcodeProduct] {
        lineStarts.indices.compactMap(decodeLine(at:))
    }

    private func decodeLine(at index: Int) -> BarcodeProduct? {
        let start = lineStarts[index]
        let end = index + 1 < lineStarts.count ? lineStarts[index + 1] : data.count
        return try? JSONDecoder().decode(BarcodeProduct.self, from: data.subdata(in: data.startIndex + start..<data.startIndex + end))
    }

    /// Every bundled barcode file, decoded on first use. A missing or
    /// corrupt file is left out.
    public static let bundled: [BarcodeCatalogue] = bundledResourceNames.compactMap { name in
        guard let url = Bundle.module.url(forResource: name, withExtension: "jsonl"),
              let data = try? Data(contentsOf: url, options: .alwaysMapped)
        else { return nil }
        return try? BarcodeCatalogue(data: data)
    }

    /// The bundled files' resource names, without the extension.
    static let bundledResourceNames = ["Barcodes-CA"]

    /// The first product with this barcode in `catalogues`, searching the
    /// region's own file first (an ISO 3166 code such as "CA"). Values are
    /// never merged between files.
    public static func product(
        for gtin: GTIN,
        region: String?,
        in catalogues: [BarcodeCatalogue] = bundled
    ) -> (product: BarcodeProduct, catalogue: BarcodeCatalogue)? {
        guard !gtin.isRestrictedCirculation else { return nil }
        let region = region?.uppercased()
        let ordered = catalogues.filter { $0.region == region } + catalogues.filter { $0.region != region }
        for catalogue in ordered {
            if let product = catalogue.product(for: gtin) { return (product, catalogue) }
        }
        return nil
    }
}
