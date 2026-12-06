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
    /// 1: product lines follow the header. 2: a block index and
    /// DEFLATE-compressed blocks of product lines follow it.
    public var formatVersion: Int
    /// The ISO 3166 region the file's products are sold in, such as "CA".
    public var region: String
    public var source: BarcodeSourceInfo
    /// How many products the file holds.
    public var count: Int
    /// How many compressed blocks hold them (format 2 only).
    public var blocks: Int?

    public init(formatVersion: Int = 1, region: String, source: BarcodeSourceInfo, count: Int, blocks: Int? = nil) {
        self.formatVersion = formatVersion
        self.region = region
        self.source = source
        self.count = count
        self.blocks = blocks
    }
}

public enum BarcodeCatalogueError: Error, Equatable {
    case missingHeader
    case unsupportedFormat(Int)
    case countMismatch(expected: Int, found: Int)
    case badIndex
}

/// One bundled barcode file. The first line is a `BarcodeFileHeader`.
///
/// - Format 1: JSON Lines, one `BarcodeProduct` per line sorted by GTIN.
///   Loading only finds where each line starts. No bundled file uses it
///   now; it still reads.
/// - Format 2 (`Barcodes-CA.bin` and `Barcodes-US.bin`): after
///   the header, an index of 18-byte records (the 14 digits of a block's
///   first GTIN, then the block's offset from the end of the index as a
///   big-endian UInt32), then the blocks: raw DEFLATE streams of product
///   lines sorted by GTIN. Loading reads only the header.
///
/// A lookup binary-searches by the GTIN at the start of each line
/// (`{"c":"…"`), in format 2 after decompressing the one block that can
/// hold it, and decodes just the line that matches. The file is never
/// decoded as a whole.
public final class BarcodeCatalogue: Sendable {
    public static let formatVersion = 1
    public static let blockedFormatVersion = 2
    /// Every product line starts with this, then the 14 digits.
    static let linePrefix = Array(#"{"c":""#.utf8)
    /// A format 2 index record: 14 digits and a 4-byte offset.
    static let indexRecordSize = 18

    enum Layout {
        /// Format 1: where each product line starts.
        case lines([Int])
        /// Format 2: where the index and the blocks start, and how many
        /// blocks there are.
        case blocks(index: Int, blocks: Int, count: Int)
    }

    public let header: BarcodeFileHeader
    private let data: Data
    private let layout: Layout

    public var region: String { header.region }
    public var source: BarcodeSourceInfo { header.source }
    public var count: Int { header.count }

    public init(data: Data) throws {
        guard let newline = data.firstIndex(of: 0x0A), newline > data.startIndex else { throw BarcodeCatalogueError.missingHeader }
        let header = try JSONDecoder().decode(BarcodeFileHeader.self, from: data.subdata(in: data.startIndex..<newline))
        let bodyStart = newline - data.startIndex + 1
        switch header.formatVersion {
        case Self.formatVersion:
            let starts = data.withUnsafeBytes { Self.lineStarts(in: $0, from: bodyStart) }
            guard header.count == starts.count else { throw BarcodeCatalogueError.countMismatch(expected: header.count, found: starts.count) }
            layout = .lines(starts)
        case Self.blockedFormatVersion:
            guard let blocks = header.blocks, blocks >= 0 else { throw BarcodeCatalogueError.badIndex }
            let blocksStart = bodyStart + blocks * Self.indexRecordSize
            guard blocksStart <= data.count else { throw BarcodeCatalogueError.badIndex }
            layout = .blocks(index: bodyStart, blocks: blocksStart, count: blocks)
        default:
            throw BarcodeCatalogueError.unsupportedFormat(header.formatVersion)
        }
        self.header = header
        self.data = data
        if case .blocks(_, _, let count) = layout {
            // Offsets must rise and stay inside the file.
            var previous = 0
            for block in 0..<count {
                let (start, end) = blockRange(block)
                guard start >= previous, start <= end, end <= data.count else { throw BarcodeCatalogueError.badIndex }
                previous = start
            }
        }
    }

    /// The product with this barcode, or `nil` when the file hasn't got it.
    public func product(for gtin: GTIN) -> BarcodeProduct? {
        let target = Array(gtin.digits.utf8)
        switch layout {
        case .lines(let starts):
            return data.withUnsafeBytes { bytes in
                Self.search(bytes, lineStarts: starts, for: target).flatMap { Self.decodeLine($0, in: bytes, lineStarts: starts) }
            }
        case .blocks:
            guard let block = block(for: target), let lines = try? decompress(block) else { return nil }
            return lines.withUnsafeBytes { bytes in
                let starts = Self.lineStarts(in: bytes, from: 0)
                return Self.search(bytes, lineStarts: starts, for: target).flatMap { Self.decodeLine($0, in: bytes, lineStarts: starts) }
            }
        }
    }

    /// Every product, decoded. For tests and the generator's checks; the
    /// app uses `product(for:)`.
    public func allProducts() throws -> [BarcodeProduct] {
        switch layout {
        case .lines(let starts):
            return data.withUnsafeBytes { bytes in
                starts.indices.compactMap { Self.decodeLine($0, in: bytes, lineStarts: starts) }
            }
        case .blocks(_, _, let count):
            var products: [BarcodeProduct] = []
            for block in 0..<count {
                let lines = try decompress(block)
                lines.withUnsafeBytes { bytes in
                    let starts = Self.lineStarts(in: bytes, from: 0)
                    products += starts.indices.compactMap { Self.decodeLine($0, in: bytes, lineStarts: starts) }
                }
            }
            return products
        }
    }

    // MARK: Format 2 blocks

    /// The first GTIN of each block (format 2), in order.
    public var blockFirstGTINs: [String] {
        guard case .blocks(let index, _, let count) = layout else { return [] }
        return (0..<count).map { block in
            let start = data.startIndex + index + block * Self.indexRecordSize
            return String(decoding: data[start..<start + 14], as: UTF8.self)
        }
    }

    /// The block whose range of GTINs can hold `target`: the last one that
    /// starts at or before it.
    private func block(for target: [UInt8]) -> Int? {
        guard case .blocks(let index, _, let count) = layout else { return nil }
        return data.withUnsafeBytes { bytes -> Int? in
            var low = 0
            var high = count - 1
            var found: Int?
            while low <= high {
                let middle = (low + high) / 2
                if Self.compare(bytes, at: index + middle * Self.indexRecordSize, with: target) <= 0 {
                    found = middle
                    low = middle + 1
                } else {
                    high = middle - 1
                }
            }
            return found
        }
    }

    /// The byte range of a block, from the file's start.
    private func blockRange(_ block: Int) -> (start: Int, end: Int) {
        guard case .blocks(let index, let blocks, let count) = layout else { return (0, 0) }
        func offset(_ block: Int) -> Int {
            data.withUnsafeBytes { bytes in
                let record = index + block * Self.indexRecordSize + 14
                return (0..<4).reduce(0) { $0 << 8 | Int(bytes[record + $1]) }
            }
        }
        let start = blocks + offset(block)
        let end = block + 1 < count ? blocks + offset(block + 1) : data.count
        return (start, end)
    }

    private func decompress(_ block: Int) throws -> [UInt8] {
        let (start, end) = blockRange(block)
        return try data.withUnsafeBytes { bytes in
            try Deflate.decompress(UnsafeRawBufferPointer(rebasing: bytes[start..<end]))
        }
    }

    // MARK: Lines

    /// Where each non-empty line starts, from `offset`.
    static func lineStarts(in bytes: UnsafeRawBufferPointer, from offset: Int) -> [Int] {
        var starts: [Int] = []
        var lineStart = offset
        for index in offset..<bytes.count where bytes[index] == 0x0A {
            if index > lineStart { starts.append(lineStart) }
            lineStart = index + 1
        }
        if lineStart < bytes.count { starts.append(lineStart) }
        return starts
    }

    /// -1, 0 or 1 as the 14 digits at `start` sort before, equal or after
    /// `target`.
    static func compare(_ bytes: UnsafeRawBufferPointer, at start: Int, with target: [UInt8]) -> Int {
        guard start + 14 <= bytes.count else { return 1 }
        for offset in 0..<14 where bytes[start + offset] != target[offset] {
            return bytes[start + offset] < target[offset] ? -1 : 1
        }
        return 0
    }

    /// The index of the line whose GTIN is `target`.
    static func search(_ bytes: UnsafeRawBufferPointer, lineStarts: [Int], for target: [UInt8]) -> Int? {
        var low = 0
        var high = lineStarts.count - 1
        while low <= high {
            let middle = (low + high) / 2
            let order = compare(bytes, at: lineStarts[middle] + linePrefix.count, with: target)
            if order == 0 { return middle }
            if order < 0 { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }

    static func decodeLine(_ index: Int, in bytes: UnsafeRawBufferPointer, lineStarts: [Int]) -> BarcodeProduct? {
        let start = lineStarts[index]
        let end = index + 1 < lineStarts.count ? lineStarts[index + 1] : bytes.count
        return try? JSONDecoder().decode(BarcodeProduct.self, from: Data(bytes[start..<end]))
    }

    // MARK: Bundled files and lookup order

    /// Every bundled barcode file, loaded on first use. A missing or
    /// corrupt file is left out.
    public static let bundled: [BarcodeCatalogue] = bundledResources.compactMap { name, pathExtension in
        guard let url = Bundle.module.url(forResource: name, withExtension: pathExtension),
              let data = try? Data(contentsOf: url, options: .alwaysMapped)
        else { return nil }
        return try? BarcodeCatalogue(data: data)
    }

    /// The bundled files' resource names and extensions.
    static let bundledResources = [("Barcodes-CA", "bin"), ("Barcodes-US", "bin")]

    /// The region whose file is searched first when the device's region
    /// has no file of its own: Canada, the app's home market.
    public static let fallbackRegion = "CA"

    /// The order `catalogues` are searched in for a device in `region` (an
    /// ISO 3166 code such as "US"): the region's own file first (or, for a
    /// region without one, `fallbackRegion`'s), then the others in the
    /// order given.
    public static func searchOrder(region: String?, in catalogues: [BarcodeCatalogue]) -> [BarcodeCatalogue] {
        let region = region?.uppercased()
        let first = catalogues.contains { $0.region == region } ? region : fallbackRegion
        return catalogues.filter { $0.region == first } + catalogues.filter { $0.region != first }
    }

    /// The first product with this barcode in `catalogues`, searched in
    /// `searchOrder`. When two files have it, the first file's product
    /// wins; values are never merged between files.
    public static func product(
        for gtin: GTIN,
        region: String?,
        in catalogues: [BarcodeCatalogue] = bundled
    ) -> (product: BarcodeProduct, catalogue: BarcodeCatalogue)? {
        products(for: gtin, region: region, in: catalogues).first
    }

    /// Every file's product with this barcode, in `searchOrder`.
    public static func products(
        for gtin: GTIN,
        region: String?,
        in catalogues: [BarcodeCatalogue] = bundled
    ) -> [(product: BarcodeProduct, catalogue: BarcodeCatalogue)] {
        guard !gtin.isRestrictedCirculation else { return [] }
        return searchOrder(region: region, in: catalogues).compactMap { catalogue in
            catalogue.product(for: gtin).map { ($0, catalogue) }
        }
    }

    /// The file a saved food with this barcode most likely came from: the
    /// one whose product has the food's name (a new food takes the
    /// product's name), else the first in `searchOrder`. When both files
    /// have the barcode, a food saved on a device in another region came
    /// from the other file, and this device's order alone would credit the
    /// wrong one.
    public static func origin(
        of gtin: GTIN,
        named name: String,
        region: String?,
        in catalogues: [BarcodeCatalogue] = bundled
    ) -> (product: BarcodeProduct, catalogue: BarcodeCatalogue)? {
        let matches = products(for: gtin, region: region, in: catalogues)
        return matches.first { $0.product.name == name } ?? matches.first
    }
}
