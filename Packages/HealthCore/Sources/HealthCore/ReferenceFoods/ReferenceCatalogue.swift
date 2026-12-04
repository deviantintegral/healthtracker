import Foundation

/// The bundled reference foods: loaded once, searched by name.
public final class ReferenceCatalogue: Sendable {
    /// The most reference matches a search returns.
    public static let searchLimit = 50

    public let sources: [ReferenceSourceInfo]
    public let foods: [ReferenceFood]
    private let entries: [Entry]
    private let byID: [String: Int]

    private struct Entry: Sendable {
        /// Every word of the name, normalised.
        var words: [String]
        /// How many leading words make up the name's first comma segment,
        /// such as 1 for "Apples, raw, with skin".
        var firstSegmentCount: Int
        var sortName: String
    }

    public convenience init(data: Data) throws {
        try self.init(file: JSONDecoder().decode(ReferenceCatalogueFile.self, from: data))
    }

    public init(file: ReferenceCatalogueFile) {
        sources = file.sources
        foods = file.foods
        entries = file.foods.map { food in
            let segments = food.name.split(separator: ",", maxSplits: 1)
            let firstSegment = segments.first.map { SearchText.words(in: String($0)) } ?? []
            return Entry(words: SearchText.words(in: food.name), firstSegmentCount: firstSegment.count, sortName: SearchText.normalize(food.name))
        }
        byID = Dictionary(file.foods.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The catalogue shipped in this package's resources, decoded on first
    /// use. `nil` only if the resource is missing or corrupt.
    public static let bundled: ReferenceCatalogue? = {
        guard let url = Bundle.module.url(forResource: "ReferenceFoods", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? ReferenceCatalogue(data: data)
    }()

    public func food(id: String) -> ReferenceFood? {
        byID[id].map { foods[$0] }
    }

    public func source(_ source: ReferenceSource) -> ReferenceSourceInfo? {
        sources.first { $0.id == source }
    }

    /// Reference foods whose names contain every word of `query` (as a word
    /// prefix, ignoring case, accents and word order), best first: by match
    /// quality, then the region's own source, then name.
    ///
    /// - Parameters:
    ///   - region: an ISO 3166 region code, such as "CA".
    ///   - excluding: IDs to leave out, such as foods already copied.
    public func search(_ query: String, region: String?, limit: Int = searchLimit, excluding: Set<String> = []) -> [ReferenceFood] {
        let queryWords = SearchText.words(in: query)
        guard !queryWords.isEmpty, limit > 0 else { return [] }
        let sourceRank = Dictionary(uniqueKeysWithValues: ReferenceSource.ranking(forRegion: region).enumerated().map { ($1, $0) })

        var matches: [(index: Int, quality: Int, source: Int)] = []
        for (index, entry) in entries.enumerated() {
            guard let quality = Self.quality(of: entry, for: queryWords), !excluding.contains(foods[index].id) else { continue }
            matches.append((index, quality, sourceRank[foods[index].source] ?? Int.max))
        }
        matches.sort { lhs, rhs in
            if lhs.quality != rhs.quality { return lhs.quality < rhs.quality }
            if lhs.source != rhs.source { return lhs.source < rhs.source }
            let lhsName = entries[lhs.index].sortName, rhsName = entries[rhs.index].sortName
            if lhsName != rhsName { return lhsName < rhsName }
            return foods[lhs.index].id < foods[rhs.index].id
        }
        return matches.prefix(limit).map { foods[$0.index] }
    }

    /// `nil` when some query word matches no name word. Otherwise 0 when
    /// every word of the name's first comma segment is matched ("apple"
    /// for "Apples, raw"), 1 when the name's first word is, 2 for any
    /// other match ("apple" for "Juice, apple").
    private static func quality(of entry: Entry, for queryWords: [String]) -> Int? {
        var matched = Array(repeating: false, count: entry.words.count)
        for queryWord in queryWords {
            var found = false
            for (position, word) in entry.words.enumerated() where word.hasPrefix(queryWord) {
                matched[position] = true
                found = true
            }
            if !found { return nil }
        }
        if entry.firstSegmentCount > 0, matched.prefix(entry.firstSegmentCount).allSatisfy({ $0 }) { return 0 }
        return matched.first == true ? 1 : 2
    }
}

/// Normalises names and queries for searching: lower case, no accents,
/// split into words of letters and digits.
public enum SearchText {
    public static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    public static func words(in text: String) -> [String] {
        normalize(text)
            .split { !($0.isLetter || $0.isNumber) }
            .map(String.init)
    }
}
