/// Reads the nutrient rows a panel's OCR text states clearly, as raw rows for
/// `LabelNormalizer`, to check a model's reading against. A row is clear when
/// one nutrient name is directly followed by one amount in a unit that fits
/// the nutrient (or none, for Calories). Anything less gives no row.
public enum OCRNutrientRows {
    public struct Reading: Equatable, Sendable {
        public var row: ScannedLabel.NutrientRow
        /// The line of OCR text that states it.
        public var line: String
    }

    public static func rows(in page: RecognizedPage) -> [ScannedLabel.NutrientRow] {
        readings(in: page).map(\.row)
    }

    /// The clear rows, from the table's cells when Vision found a table,
    /// otherwise the recognised lines, otherwise the transcript. Lines that
    /// state different amounts for one nutrient give nothing for it. Without
    /// a table, two or more lines that hold only an amount are a second
    /// column, and no row is clear.
    public static func readings(in page: RecognizedPage) -> [Reading] {
        agreed(candidates(in: page).filter { !$0.isDamaged })
    }

    /// Rows whose name OCR damaged in a way that still points at one nutrient
    /// (`damagedName`): "Calorie s 150", "Sugers / Sucnes 1 g". They can
    /// confirm a value the model read, and are too weak to fill or replace
    /// one. None is given for a nutrient that another line names clearly with
    /// an amount, even one that gives no row: two columns, or lines that
    /// disagree.
    static func damagedRows(in page: RecognizedPage) -> [ScannedLabel.NutrientRow] {
        let texts = page.tableRows.isEmpty ? recognisedLines(page) : lines(page.tableRows.flatMap { $0 })
        let named = Set(texts.flatMap(segments).filter { !$0.amounts.isEmpty }.compactMap { segment in
            // Salt is where sodium comes from when a label states only salt.
            name(segment.words).map { $0.1 ?? .sodium }
        })
        return agreed(candidates(in: page).filter { candidate in
            candidate.isDamaged && candidate.key.nutrient.map { !named.contains($0) } ?? false
        }).map(\.row)
    }

    private static func candidates(in page: RecognizedPage) -> [Candidate] {
        let recognised = recognisedLines(page)
        if page.tableRows.isEmpty, recognised.filter(isLoneAmount).count >= 2 { return [] }
        return page.tableRows.isEmpty
            ? recognised.flatMap(scan)
            : page.tableRows.flatMap(scan(tableRow:))
    }

    private static func recognisedLines(_ page: RecognizedPage) -> [String] {
        lines(page.prominentLines.isEmpty ? [page.transcript] : page.prominentLines)
    }

    /// The candidates' readings, one for each key, without those whose
    /// amounts differ.
    private static func agreed(_ found: [Candidate]) -> [Reading] {
        let amounts = Dictionary(grouping: found, by: \.key).mapValues { Set($0.map(\.value)) }
        var seen: Set<Key> = []
        return found.compactMap { candidate in
            guard amounts[candidate.key]?.count == 1, seen.insert(candidate.key).inserted else { return nil }
            return candidate.reading
        }
    }

    /// What two rows must agree on. A label states energy in kcal and in kJ.
    private struct Key: Hashable {
        /// Nil for salt.
        var nutrient: Nutrient?
        var kilojoules = false
    }

    private struct Candidate {
        var key: Key
        /// In grams for a mass, so "0.1 g" and "100 mg" agree.
        var value: Double
        var reading: Reading
        /// The name isn't clear, only recognisable (`damagedName`).
        var isDamaged: Bool
    }

    private struct Amount {
        var number: String
        var unit: String
    }

    /// A stretch of a line: the words before some amounts.
    private struct Segment {
        var words: [String] = []
        var amounts: [Amount] = []
    }

    private static func lines(_ texts: [String]) -> [String] {
        texts.flatMap { $0.split(whereSeparator: \.isNewline).map(String.init) }
    }

    /// Each cell's lines are read apart. An amount alone on a line, in this
    /// cell or another, is a second column, so the rows it could belong to
    /// aren't clear.
    private static func scan(tableRow cells: [String]) -> [Candidate] {
        let alone = cells.flatMap { lines([$0]).flatMap(loneAmounts) }
        return cells.flatMap { lines([$0]).flatMap(scan) }.filter { candidate in
            !alone.contains { key(candidate.key.nutrient, $0) == candidate.key }
        }
    }

    /// The amounts on a line that no words name.
    private static func loneAmounts(_ line: String) -> [Amount] {
        segments(line).filter { $0.words.allSatisfy { foldedWords($0).isEmpty } }.flatMap(\.amounts)
    }

    /// Whether a line is only amounts, at least one a mass or an energy.
    /// Percentages are already dropped.
    private static func isLoneAmount(_ line: String) -> Bool {
        segments(line).allSatisfy { $0.words.allSatisfy { foldedWords($0).isEmpty } }
            && loneAmounts(line).contains { LabelUnit($0.unit) != nil }
    }

    private static func scan(_ line: String) -> [Candidate] {
        segments(line).flatMap { segment -> [Candidate] in
            let clear = name(segment.words)
            guard let (name, nutrient) = clear ?? damagedName(segment.words) else { return [] }
            // Amounts that don't fit (a bare number after a mass) are dropped,
            // unless the first one is the amount that doesn't fit.
            let fitting = segment.amounts.compactMap { amount in key(nutrient, amount).map { ($0, amount) } }
            guard let first = segment.amounts.first, key(nutrient, first) != nil else { return [] }
            // A bare number before another amount can be a number split at
            // its thousands ("1 046 kJ"), not Calories.
            if first.unit.isEmpty, segment.amounts.count > 1 { return [] }
            return fitting.compactMap { key, amount in
                guard fitting.filter({ $0.0 == key }).count == 1, let number = LabelNumber.parse(amount.number) else { return nil }
                let grams = LabelUnit(amount.unit)?.grams
                return Candidate(
                    key: key, value: number * (grams ?? 1),
                    reading: Reading(row: .init(name: name, amount: amount.number, unit: amount.unit), line: line),
                    isDamaged: clear == nil
                )
            }
        }
    }

    /// The amount's key for `nutrient` (nil for salt), or nil when its unit
    /// doesn't fit.
    private static func key(_ nutrient: Nutrient?, _ amount: Amount) -> Key? {
        let unit = LabelUnit(amount.unit)
        if nutrient == .energy {
            switch unit {
            case .kilojoules?: return Key(nutrient: nutrient, kilojoules: true)
            case .kilocalories?: return Key(nutrient: nutrient)
            case nil where amount.unit.isEmpty: return Key(nutrient: nutrient)
            default: return nil
            }
        }
        return unit?.grams == nil ? nil : Key(nutrient: nutrient)
    }

    /// Splits a line into words and the amounts that follow them, dropping
    /// percentages.
    private static func segments(_ line: String) -> [Segment] {
        var tokens = tokens(line)[...]
        var segments = [Segment()]
        while var token = tokens.popFirst() {
            if token == "<", let next = tokens.popFirst() { token += next }
            let (number, inlineUnit) = LabelNormalizer.splitAmount(token)
            guard LabelNumber.parse(number) != nil else {
                // A "/" or "+" between amounts doesn't start another name.
                if !segments[segments.count - 1].amounts.isEmpty {
                    if foldedWords(token).isEmpty { continue }
                    segments.append(Segment())
                }
                segments[segments.count - 1].words.append(token)
                continue
            }
            var unit = inlineUnit
            if unit.isEmpty, let next = tokens.first, LabelUnit(next) != nil, !headsAPercentColumn(next, tokens.dropFirst()) {
                unit = next
                tokens.removeFirst()
            }
            if LabelUnit(unit) == .percent { continue }
            segments[segments.count - 1].amounts.append(Amount(number: number, unit: unit))
        }
        return segments
    }

    /// Words, numbers and separators. "/" is its own token except in a
    /// fraction, and brackets and footnote marks are dropped.
    private static func tokens(_ line: String) -> [String] {
        let characters = Array(line)
        var spaced = ""
        for (index, character) in characters.enumerated() {
            switch character {
            case "(", ")", "|":
                spaced += " "
            case "/" where !(index > 0 && characters[index - 1].isNumber && characters.dropFirst(index + 1).first?.isNumber == true):
                spaced += " / "
            default:
                spaced.append(character)
            }
        }
        let marks: Set<Character> = ["*", "†", ":", ";", ".", ","]
        return spaced.split(whereSeparator: \.isWhitespace).compactMap { word in
            var word = word
            while let last = word.last, marks.contains(last) { word.removeLast() }
            return word.isEmpty ? nil : String(word)
        }
    }

    /// "%" before "Daily Value" titles a column; it isn't the number's unit.
    private static func headsAPercentColumn(_ token: String, _ following: ArraySlice<String>) -> Bool {
        guard token == "%", let next = following.first else { return false }
        return ["daily", "dv", "valeur", "vq"].contains(foldedWords(next).first ?? "")
    }

    /// The nutrient (nil for salt) a segment's words name, and the name to
    /// give the row. The words must name nothing else, and the ones next to
    /// the amount (after a "/", the second language's) must be the name's
    /// own: "Soluble Fiber" is a row under fibre, not fibre.
    private static func name(_ words: [String]) -> (String, Nutrient?)? {
        let text = words.joined(separator: " ").drop { !$0.isLetter }
        if NutrientNameMatcher.match(String(text)) == .unknown { return repairedName(words) }
        // "Saturated + Trans 1 g" names two nutrients with one amount.
        let parts = words.split { ["+", "&", "and", "et"].contains($0.lowercased()) }
        let matches = parts.map { NutrientNameMatcher.match($0.joined(separator: " ")) }.filter { $0 != .unknown }
        guard let match = matches.first, matches.allSatisfy({ $0 == match }),
              let nearest = words.split(separator: "/").last,
              NutrientNameMatcher.ends(foldedWords(nearest.joined(separator: " ")), inNameOf: match)
        else { return nil }
        switch match {
        case .nutrient(let nutrient): return (String(text), nutrient)
        case .salt: return (String(text), nil)
        case .ignored, .unknown: return nil
        }
    }

    /// OCR can drop or misread a row's first letter ("odium", "botassium").
    /// The name counts when only one nutrient's long name fits.
    private static func repairedName(_ words: [String]) -> (String, Nutrient?)? {
        let folded = foldedWords(words.joined(separator: " "))
        guard folded.count == 1, let word = folded.first else { return nil }
        var fits: [Nutrient: String] = [:]
        for case (let nutrient, let name) in NutrientNameMatcher.longNames
        where name.dropFirst() == word[...] || name.dropFirst() == word.dropFirst() {
            fits[nutrient] = fits[nutrient] ?? name
        }
        guard fits.count == 1, let (nutrient, name) = fits.first else { return nil }
        return (name, nutrient)
    }

    /// A name OCR damaged elsewhere, when either holds:
    ///
    /// - It is one word split in two: "Calorie s".
    /// - It is a name in two languages, one word each, and both sides point
    ///   at the same nutrient though a letter after the first is off:
    ///   "Sugers / Sucnes". One side alone isn't enough. The first letter
    ///   counts because "nsaturated" is unsaturated fat.
    ///
    /// Any other word ("Added Sugers", "Calorie s from Fat") could name
    /// another row, so it gives nothing.
    private static func damagedName(_ words: [String]) -> (String, Nutrient?)? {
        let sides = words.split(separator: "/", omittingEmptySubsequences: false)
            .map { foldedWords($0.joined(separator: " ")) }
        let found = sides.map { side -> (name: String, nutrient: Nutrient)? in
            let word = side.joined()
            if let nutrient = NutrientNameMatcher.oneWordNames[word], side.count <= 2 { return (word, nutrient) }
            guard sides.count == 2, side.count == 1 else { return nil }
            let fits = NutrientNameMatcher.longNames.filter { word.first == $0.1.first && PackageText.isClose(word, to: $0.1) }
            guard let (nutrient, name) = fits.first, fits.allSatisfy({ $0.0 == nutrient }) else { return nil }
            return (name, nutrient)
        }
        guard sides.count <= 2, let first = found.first ?? nil, found.allSatisfy({ $0?.nutrient == first.nutrient }) else { return nil }
        return (first.name, first.nutrient)
    }
}
