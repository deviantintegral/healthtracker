import Foundation

/// The bundled reference foods: loaded once, searched by name.
public final class ReferenceCatalogue: Sendable {
    /// The most reference matches a search returns.
    public static let searchLimit = 50

    public let sources: [ReferenceSourceInfo]
    public let foods: [ReferenceFood]
    private let entries: [Entry]
    private let byID: [String: Int]
    /// Everyday forms by query key (`EverydayForms.byQuery`).
    private let everydayForms: [String: [String]]

    private struct Entry: Sendable {
        /// Every word of the name, normalised.
        var words: [String]
        /// How many leading words make up the name's first comma segment,
        /// such as 1 for "Apples, raw, with skin".
        var firstSegmentCount: Int
        /// How many leading words make up its first two segments, such as
        /// 2 for "Apples, raw, with skin".
        var twoSegmentCount: Int
        /// How many leading words are a group's name (`GroupPrefixes`),
        /// such as 1 for "Grains, rice, white"; 0 without one.
        var groupPrefixCount: Int
        /// The word counts of the first and the first two segments after
        /// the group's name: 1 and 2 for "Grains, rice, white".
        var foodFirstCount: Int
        var foodTwoCount: Int
        /// The group's words, when its dataset's groups are searched
        /// (`ReferenceDataset.searchesGroup`); otherwise empty.
        var groupWords: [String]
        /// 1 when the dataset comes after its source's others
        /// (`ReferenceDataset.searchesAfterItsSource`); otherwise 0.
        var datasetOrder: Int
        /// The name's words in `EverydayForms.processedWords`.
        var processedWords: [String]
        /// The normalised name, without a group's name before it.
        var sortName: String
    }

    public convenience init(data: Data) throws {
        try self.init(file: JSONDecoder().decode(ReferenceCatalogueFile.self, from: data))
    }

    /// - Parameter everydayForms: reference IDs to show first for a whole
    ///   query, keyed by `EverydayForms.key(for:)`.
    /// - Parameter groupPrefixes: each source's group names that come
    ///   before a food's own name, as `GroupPrefixes.key(for:)` writes them.
    public init(
        file: ReferenceCatalogueFile,
        everydayForms: [String: [String]] = EverydayForms.byQuery,
        groupPrefixes: [ReferenceSource: Set<String>] = GroupPrefixes.bySource
    ) {
        sources = file.sources
        foods = file.foods
        self.everydayForms = everydayForms
        entries = file.foods.map { food in
            let parts = food.name.split(separator: ",", omittingEmptySubsequences: false)
            let segments = parts.map { SearchText.words(in: String($0)).count }
            let words = SearchText.words(in: food.name)
            // A group's name counts only when a food's name follows it.
            let hasGroupPrefix = parts.count > 1 && segments[1] > 0
                && groupPrefixes[food.source]?.contains(GroupPrefixes.key(for: String(parts[0]))) == true
            return Entry(
                words: words,
                firstSegmentCount: segments.first ?? 0,
                twoSegmentCount: segments.prefix(2).reduce(0, +),
                groupPrefixCount: hasGroupPrefix ? segments[0] : 0,
                foodFirstCount: hasGroupPrefix ? segments[1] : 0,
                foodTwoCount: hasGroupPrefix ? segments[1...].prefix(2).reduce(0, +) : 0,
                groupWords: food.dataset.searchesGroup ? SearchText.words(in: food.group) : [],
                datasetOrder: food.dataset.searchesAfterItsSource ? 1 : 0,
                processedWords: words.filter { EverydayForms.processedWords.contains($0) },
                sortName: SearchText.normalize(hasGroupPrefix ? parts.dropFirst().joined(separator: ",").trimmingCharacters(in: .whitespaces) : food.name)
            )
        }
        byID = Dictionary(file.foods.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public func food(id: String) -> ReferenceFood? {
        byID[id].map { foods[$0] }
    }

    public func source(_ source: ReferenceSource) -> ReferenceSourceInfo? {
        sources.first { $0.id == source }
    }

    /// Reference foods whose names contain every word of `query` (as a word
    /// prefix, ignoring case, accents and word order), best first: by match
    /// quality, then the region's own source, then name. Within a source,
    /// FNDDS's foods as eaten come after USDA's other datasets' foods, and
    /// names with a processed form's word ("Milk, condensed", "Egg, dried";
    /// `EverydayForms.processedWords`) come after plain names, unless the
    /// query has that word.
    ///
    /// A name that starts with its source's group ("Grains, rice, white";
    /// `GroupPrefixes`) is also matched and sorted as the name after the
    /// group ("rice, white"), and takes the better of the two qualities.
    ///
    /// When the whole query is a staple's ("milk"), its everyday forms
    /// (`EverydayForms`) that match come before everything else: the
    /// region's own source first, each source's in the list's order.
    /// FNDDS foods also match by their category's words ("stir fry" for
    /// "Stir-fry and soy-based sauce mixtures"), after every name match.
    ///
    /// Better matches always come first. When the matches of one quality
    /// don't all fit in what's left of `limit`, the places are shared
    /// between sources in turn (the region's own first), so one source's
    /// long run of names (USDA's canned, dried and frozen apples) can't
    /// crowd another source's plain apple out of the list.
    ///
    /// - Parameters:
    ///   - region: an ISO 3166 region code, such as "CA".
    ///   - excluding: IDs to leave out, such as foods already copied.
    public func search(_ query: String, region: String?, limit: Int = searchLimit, excluding: Set<String> = []) -> [ReferenceFood] {
        let queryWords = SearchText.words(in: query)
        guard !queryWords.isEmpty, limit > 0 else { return [] }
        let sourceRank = Dictionary(uniqueKeysWithValues: ReferenceSource.ranking(forRegion: region).enumerated().map { ($1, $0) })

        let everyday = everydayForms[queryWords.joined(separator: " ")] ?? []
        let everydayRank = Dictionary(everyday.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })

        var matches: [(index: Int, quality: Int, source: Int, everyday: Int, processed: Bool)] = []
        for (index, entry) in entries.enumerated() {
            guard var quality = Self.quality(of: entry, for: queryWords), !excluding.contains(foods[index].id) else { continue }
            let rank = everydayRank[foods[index].id]
            // Everyday forms make a tier of their own, before quality 0.
            if rank != nil { quality = -1 }
            let processed = entry.processedWords.contains { word in !queryWords.contains { word.hasPrefix($0) } }
            matches.append((index, quality, sourceRank[foods[index].source] ?? Int.max, rank ?? 0, processed))
        }
        matches.sort { lhs, rhs in
            if lhs.quality != rhs.quality { return lhs.quality < rhs.quality }
            if lhs.source != rhs.source { return lhs.source < rhs.source }
            if lhs.everyday != rhs.everyday { return lhs.everyday < rhs.everyday }
            let lhsOrder = entries[lhs.index].datasetOrder, rhsOrder = entries[rhs.index].datasetOrder
            if lhsOrder != rhsOrder { return lhsOrder < rhsOrder }
            if lhs.processed != rhs.processed { return !lhs.processed }
            let lhsName = entries[lhs.index].sortName, rhsName = entries[rhs.index].sortName
            if lhsName != rhsName { return lhsName < rhsName }
            return foods[lhs.index].id < foods[rhs.index].id
        }
        guard matches.count > limit else { return matches.map { foods[$0.index] } }

        // The positions (in `matches`) that make the list.
        var kept: [Int] = []
        var start = 0
        while start < matches.count, kept.count < limit {
            let quality = matches[start].quality
            let end = matches[start...].firstIndex { $0.quality != quality } ?? matches.endIndex
            let room = limit - kept.count
            if end - start <= room {
                kept += start..<end
            } else {
                // Sorted by source within the quality, so each source's run
                // is already in order (plain names before processed ones).
                let runs = Dictionary(grouping: start..<end) { matches[$0].source }
                    .sorted { $0.key < $1.key }
                    .map(\.value)
                var round = 0
                while kept.count < limit {
                    for run in runs where round < run.count && kept.count < limit {
                        kept.append(run[round])
                    }
                    round += 1
                }
            }
            start = end
        }
        return kept.sorted().map { foods[matches[$0].index] }
    }

    /// `nil` when some query word matches no name word (or searched group
    /// word). Otherwise 0 when every word of the name's first comma segment
    /// is matched ("apple" for "Apples, raw"), 1 when some word of it is
    /// ("flour" for "Wheat flour, white"), 2 when a word of the second
    /// segment is ("flour" for "Grains, wheat flour"), 3 for a match
    /// further on ("flour" for "Chicken, back, flour coated"), and 4 when
    /// some query word matches only the group ("stir" for "Orange chicken"
    /// in "Stir-fry and soy-based sauce mixtures").
    ///
    /// After a group's name (`GroupPrefixes`), the segments are also
    /// counted from the food's own name, and the better result is used:
    /// "rice" is 0 for "Grains, rice, white", and so is "grains".
    private static func quality(of entry: Entry, for queryWords: [String]) -> Int? {
        var matched = Array(repeating: false, count: entry.words.count)
        var groupOnly = false
        for queryWord in queryWords {
            var found = false
            for (position, word) in entry.words.enumerated() where word.hasPrefix(queryWord) {
                matched[position] = true
                found = true
            }
            if !found {
                guard entry.groupWords.contains(where: { $0.hasPrefix(queryWord) }) else { return nil }
                groupOnly = true
            }
        }
        if groupOnly { return 4 }
        let whole = quality(of: matched[...], firstCount: entry.firstSegmentCount, twoCount: entry.twoSegmentCount)
        guard entry.groupPrefixCount > 0 else { return whole }
        return min(whole, quality(of: matched.dropFirst(entry.groupPrefixCount), firstCount: entry.foodFirstCount, twoCount: entry.foodTwoCount))
    }

    /// The quality of a name's matched words, given how many of them make
    /// up its first segment and its first two.
    private static func quality(of matched: ArraySlice<Bool>, firstCount: Int, twoCount: Int) -> Int {
        let first = matched.prefix(firstCount)
        if !first.isEmpty, first.allSatisfy({ $0 }) { return 0 }
        if first.contains(true) { return 1 }
        if matched.prefix(twoCount).contains(true) { return 2 }
        return 3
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

    /// Case- and diacritic-insensitive match of a user's food on name or
    /// brand: the text anywhere in either, or every word of it starting a
    /// word of them in any order, as reference food search matches ("apple
    /// raw" finds "Apple, raw, with skin"). An empty search matches
    /// everything.
    public static func matches(_ text: String, name: String, brand: String?) -> Bool {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return true }
        if name.localizedStandardContains(text) || (brand?.localizedStandardContains(text) ?? false) { return true }
        let queryWords = words(in: text)
        guard !queryWords.isEmpty else { return false }
        let candidateWords = words(in: name) + words(in: brand ?? "")
        return queryWords.allSatisfy { query in candidateWords.contains { $0.hasPrefix(query) } }
    }
}
