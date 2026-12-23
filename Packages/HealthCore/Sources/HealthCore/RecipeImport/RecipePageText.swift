import Foundation

/// Turns a downloaded web page into plain text: for recipe blocks' strings,
/// for pages without a block (whose text goes to the method splitter and
/// the on-device model), and for the page's title.
public enum RecipePageText {
    /// The most page text the on-device model is given, in characters
    /// (about 1,500 to 2,000 tokens). With the instructions, the output
    /// schema and the response it stays well inside the on-device context
    /// (LabelScanning's `PromptBudget` reserves 2,000 tokens of an 8,192
    /// token window for those).
    public static let modelTextLimit = 6_000

    /// How much text before an "Ingredients" heading the model also gets,
    /// for the recipe's title and yield.
    public static let modelTextLead = 1_200

    /// The page's visible text, one block (paragraph, list item, heading,
    /// table row) per line. Scripts, styles, navigation, footers, buttons
    /// and comments are dropped. Headers stay: an article's header often
    /// holds the recipe's title.
    public static func visibleText(html: String) -> String {
        var text = html
        text = text.replacingOccurrences(of: #"(?s)<!--.*?-->"#, with: " ", options: .regularExpression)
        for element in ["script", "style", "noscript", "nav", "footer", "svg", "template", "iframe", "button", "select"] {
            text = text.replacingOccurrences(
                of: "(?is)<\(element)\\b[^>]*>.*?</\(element)\\s*>",
                with: "\n",
                options: .regularExpression
            )
        }
        return plainText(fromMarkup: text)
    }

    /// Markup as plain text: block tags become line breaks, other tags are
    /// removed, entities are decoded and spaces collapsed. Empty lines are
    /// dropped.
    public static func plainText(fromMarkup markup: String) -> String {
        var text = markup.replacingOccurrences(
            of: #"(?i)<\s*(?:br|/?p|/?div|/?li|/?ul|/?ol|/?h[1-6]|/?tr|/?table|/?section|/?article|/?blockquote|/?dt|/?dd|/?figcaption)\b[^>]*>"#,
            with: "\n",
            options: .regularExpression
        )
        text = text.replacingOccurrences(of: #"<[^>]*>"#, with: "", options: .regularExpression)
        text = HTMLEntities.decode(text)
        return text
            .components(separatedBy: .newlines)
            .map { $0.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// One line of text from markup, such as a recipe block's name or an
    /// ingredient: tags removed, entities decoded, spaces collapsed.
    public static func line(fromMarkup markup: String) -> String {
        plainText(fromMarkup: markup)
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    /// The page's title, from its `og:title` meta tag or `<title>`, for
    /// pages without a recipe block. `nil` when it has neither.
    public static func title(html: String) -> String? {
        let patterns = [
            #"<meta\s[^>]*property\s*=\s*["']og:title["'][^>]*content\s*=\s*"([^"]*)""#,
            #"<meta\s[^>]*property\s*=\s*["']og:title["'][^>]*content\s*=\s*'([^']*)'"#,
            #"<meta\s[^>]*content\s*=\s*"([^"]*)"[^>]*property\s*=\s*["']og:title["']"#,
            #"<title\b[^>]*>(.*?)</title\s*>"#,
        ]
        for pattern in patterns {
            if let value = firstCapture(pattern, in: html) {
                let title = line(fromMarkup: value)
                if !title.isEmpty { return title }
            }
        }
        return nil
    }

    /// The part of the page text the model reads: from a little before an
    /// "Ingredients" heading, capped at `modelTextLimit`. Without a
    /// heading, the start of the text.
    public static func modelText(_ text: String) -> String {
        // Works on lines, not character offsets: "\r\n" is one Character
        // but two separators to `components(separatedBy:)`.
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: .newlines)
        guard let heading = lines.firstIndex(where: RecipeHeadings.isIngredientsHeading) else {
            return String(text.prefix(modelTextLimit))
        }
        var lead = ""
        for line in lines[..<heading].reversed() {
            let candidate = line + "\n" + lead
            guard candidate.count <= modelTextLead else { break }
            lead = candidate
        }
        let rest = lines[heading...].joined(separator: "\n")
        return String((lead + rest).prefix(modelTextLimit))
    }

    static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text)
        else { return nil }
        return String(text[range])
    }
}

/// Section headings in recipe text, shared by the method splitter and the
/// fallback ingredient reader.
enum RecipeHeadings {
    static let ingredients: Set<String> = ["ingredients", "ingredient", "you will need", "you'll need"]
    static let method: Set<String> = ["method", "instructions", "directions", "preparation", "steps"]
    static let after: Set<String> = ["notes", "note", "nutrition", "comments", "reviews"]

    /// The line as a heading key: lower case, without list markers, colons
    /// and "#", such as "method" for "METHOD:". A curly apostrophe reads as
    /// a straight one, so both match.
    static func key(_ line: String) -> String {
        line.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: CharacterSet(charactersIn: " \t#*:•-–—").union(.whitespaces))
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    static func isIngredientsHeading(_ line: String) -> Bool {
        ingredients.contains(key(line))
    }

    static func isMethodHeading(_ line: String) -> Bool {
        method.contains(key(line))
    }

    /// A heading that ends the method, such as "Notes", "Recipe Notes",
    /// "Nutrition Information" or "Reviews (12)": a short line with one of
    /// the words.
    static func isAfterMethodHeading(_ line: String) -> Bool {
        let words = key(line).split { !$0.isLetter }.map(String.init)
        guard !words.isEmpty, words.count <= 4 else { return false }
        return words.contains(where: after.contains)
    }
}

/// Decodes HTML character references: the common named ones and numeric
/// ones (`&#189;`, `&#xBD;`).
enum HTMLEntities {
    private static let named: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
        "frac12": "½", "frac14": "¼", "frac34": "¾", "frac13": "⅓", "frac23": "⅔", "frac18": "⅛",
        "deg": "°", "ndash": "–", "mdash": "—", "hellip": "…", "times": "×",
        "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "laquo": "«", "raquo": "»",
        "eacute": "é", "egrave": "è", "ecirc": "ê", "agrave": "à", "acirc": "â", "ccedil": "ç",
        "icirc": "î", "iuml": "ï", "ocirc": "ô", "ugrave": "ù", "ucirc": "û", "uuml": "ü",
        "ntilde": "ñ", "auml": "ä", "ouml": "ö", "szlig": "ß", "copy": "©", "reg": "®", "trade": "™",
    ]

    static func decode(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            guard character == "&",
                  let semicolon = text[index...].prefix(12).firstIndex(of: ";")
            else {
                result.append(character)
                index = text.index(after: index)
                continue
            }
            let name = String(text[text.index(after: index)..<semicolon])
            if let replacement = decodeReference(name) {
                result += replacement
                index = text.index(after: semicolon)
            } else {
                result.append(character)
                index = text.index(after: index)
            }
        }
        return result
    }

    private static func decodeReference(_ name: String) -> String? {
        if name.hasPrefix("#") {
            let digits = name.dropFirst()
            let value: UInt32? = if digits.first == "x" || digits.first == "X" {
                UInt32(digits.dropFirst(), radix: 16)
            } else {
                UInt32(digits)
            }
            return value.flatMap(Unicode.Scalar.init).map { String(Character($0)) }
        }
        return named[name.lowercased()]
    }
}
