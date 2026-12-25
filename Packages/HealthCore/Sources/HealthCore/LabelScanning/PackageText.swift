import Foundation

/// The words a package's photos show, to check the model's name and brand
/// against. The match is tolerant, because OCR misreads large type.
struct PackageText {
    /// Shorter words are only matched exactly: "Kit" isn't "Kat".
    private static let shortestLooseWord = 5

    /// Cyrillic and Greek letters that look like Latin ones, as `foldedWords`
    /// leaves them (lower case, without accents), by their capitals' shapes.
    private static let lookalikes: [Character: Character] = [
        // Cyrillic
        "а": "a", "в": "b", "е": "e", "к": "k", "м": "m", "н": "h", "о": "o",
        "р": "p", "с": "c", "т": "t", "у": "y", "х": "x",
        // Greek
        "α": "a", "β": "b", "ε": "e", "ζ": "z", "η": "h", "ι": "i", "κ": "k",
        "μ": "m", "ν": "n", "ο": "o", "ρ": "p", "τ": "t", "υ": "y", "χ": "x",
    ]

    /// Each line's words. Only words on one line are read as a split word.
    private let lines: [[String]]
    private let words: Set<String>

    init(_ pages: [RecognizedPage]) {
        var texts: [String] = []
        for page in pages {
            texts.append(page.transcript)
            texts += page.prominentLines
            texts += page.tableRows.joined()
        }
        lines = texts
            .flatMap { $0.split(whereSeparator: \.isNewline) }
            .map { Self.matchable(String($0)) }
        words = Set(lines.joined())
    }

    /// The words of `field` that aren't in the text, as the field writes
    /// them, each once and in its order.
    func missingWords(in field: String) -> [String] {
        let printed = field.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let folded = printed.map { Self.matchable($0).joined() }
        var seen: Set<String> = []
        return printed.indices
            .filter { !has(folded[$0]) && !isSplit(folded[$0]) && !isJoined(folded, at: $0) }
            .filter { seen.insert(folded[$0]).inserted }
            .map { printed[$0] }
    }

    private static func matchable(_ text: String) -> [String] {
        foldedWords(text).map { word in String(word.map { lookalikes[$0] ?? $0 }) }
    }

    /// The text has the word, or for a long word, one a letter off.
    private func has(_ word: String) -> Bool {
        words.contains(word) || words.contains { Self.isClose($0, to: word) }
    }

    /// The text has the word in two halves: "WOW SUTTER" for "Wowbutter".
    private func isSplit(_ word: String) -> Bool {
        lines.contains { line in
            zip(line, line.dropFirst()).contains { first, second in
                let joined = first + second
                return joined == word || Self.isClose(joined, to: word)
            }
        }
    }

    /// The text has the word joined to the field's words next to it:
    /// "OLDELPASO" for "Old El Paso".
    private func isJoined(_ field: [String], at index: Int) -> Bool {
        (0...index).contains { start in
            (index..<field.count).contains { end in
                start < end && has(field[start...end].joined())
            }
        }
    }

    /// Whether `other` is `word` with at most one letter replaced, added or
    /// missing. Only for words long enough to tell apart.
    private static func isClose(_ other: String, to word: String) -> Bool {
        guard word.count(where: \.isLetter) >= shortestLooseWord, abs(other.count - word.count) <= 1 else {
            return false
        }
        let (a, b) = (Array(other), Array(word))
        var start = 0
        while start < min(a.count, b.count), a[start] == b[start] { start += 1 }
        // Past the first difference, the rest must be equal.
        let skipA = a.count >= b.count ? 1 : 0
        let skipB = b.count >= a.count ? 1 : 0
        return a.dropFirst(start + skipA).elementsEqual(b.dropFirst(start + skipB))
    }
}
