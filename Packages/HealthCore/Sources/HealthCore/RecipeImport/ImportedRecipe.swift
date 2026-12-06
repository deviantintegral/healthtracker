import Foundation

/// A recipe read from a web page or from photos, before the user reviews
/// it: every source (a page's recipe block, the on-device model, or the
/// deterministic fallback) produces one. Values stay as written, and
/// optional fields stay empty rather than guessed. Nothing here is saved;
/// it only pre-fills the recipe editor.
public struct ImportedRecipe: Equatable, Sendable {
    /// Where the recipe came from.
    public enum Source: Equatable, Sendable {
        /// A web page, by the link the user imported (after
        /// `RecipeLink`'s normalisation). Stored with the recipe.
        case link(String)
        /// Photos, for the editor's notice only.
        case photos(count: Int)
    }

    /// One ingredient line exactly as the recipe wrote it, such as
    /// "2 cups flour, sifted".
    public struct Line: Equatable, Sendable {
        public var text: String
        /// The model said it couldn't read this line clearly. Such lines
        /// are never matched automatically.
        public var isUncertain: Bool

        public init(_ text: String, isUncertain: Bool = false) {
            self.text = text
            self.isUncertain = isUncertain
        }
    }

    public var name: String
    /// The yield as written, such as "Serves 4" or "4-6 servings". Empty
    /// when the recipe doesn't say.
    public var yield: String
    public var ingredients: [Line]
    /// The method as plain text, one step per paragraph. `nil` when none
    /// was found.
    public var method: String?
    public var source: Source?

    public init(name: String = "", yield: String = "", ingredients: [Line] = [], method: String? = nil, source: Source? = nil) {
        self.name = name
        self.yield = yield
        self.ingredients = ingredients
        self.method = method
        self.source = source
    }

    /// The servings the yield gives, if it can be read. A range gives its
    /// lower number (`yieldIsRange` says so, for the editor's notice).
    public var servings: Double? { RecipeYield.parse(yield)?.servings }

    /// Whether the yield was a range, such as "4-6 servings".
    public var yieldIsRange: Bool { RecipeYield.parse(yield)?.isRange ?? false }

    /// A recipe read from plain text without the model (it is unavailable
    /// or failed): the yield line, the lines that start with a quantity,
    /// and the method under its heading. The name is the page's title,
    /// when there is one; photos leave it for the user.
    public static func fromText(_ text: String, title: String? = nil, source: Source? = nil) -> ImportedRecipe {
        ImportedRecipe(
            name: title ?? "",
            yield: IngredientLineParser.yieldLine(in: text) ?? "",
            ingredients: IngredientLineParser.ingredientLines(in: text).map { Line($0) },
            method: RecipeMethodSplitter.method(in: text),
            source: source
        )
    }

    /// The link to store with the recipe: only web page imports have one.
    public var sourceLink: String? {
        if case .link(let link) = source { return link }
        return nil
    }
}

/// Normalises a link the user typed or pasted, for the page loader and the
/// recipe editor's Source field: trims it, adds `https://` when it has no
/// scheme, upgrades `http` to `https`, and accepts only web links with a
/// host. The app never downloads a stored link on its own.
public enum RecipeLink {
    public enum Parsed: Equatable, Sendable {
        /// Nothing was entered.
        case empty
        /// A web link, normalised, such as `https://example.com/recipe`.
        case valid(String)
        /// Not a web link (another scheme, no host, spaces).
        case invalid
    }

    public static func parse(_ text: String) -> Parsed {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        guard !trimmed.contains(where: \.isWhitespace) else { return .invalid }

        let withScheme: String
        if trimmed.range(of: "://") != nil {
            withScheme = trimmed
        } else if let colon = trimmed.firstIndex(of: ":"),
                  trimmed[..<colon].range(of: #"^[A-Za-z][A-Za-z0-9+.-]*$"#, options: .regularExpression) != nil,
                  !(trimmed[trimmed.index(after: colon)...].first?.isNumber ?? false) {
            // A scheme with no "//", such as "mailto:" or "javascript:". A
            // digit after the colon is a port ("example.com:8080").
            return .invalid
        } else {
            withScheme = "https://" + trimmed
        }

        guard var components = URLComponents(string: withScheme),
              let scheme = components.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = components.host, !host.isEmpty
        else { return .invalid }
        components.scheme = "https"
        guard let string = components.url?.absoluteString else { return .invalid }
        return .valid(string)
    }

    /// The normalised link, or `nil` when the text is empty or not a web
    /// link.
    public static func normalized(_ text: String) -> String? {
        if case .valid(let link) = parse(text) { return link }
        return nil
    }
}

/// Reads how many servings a recipe makes from its yield: "Serves 4",
/// "4 servings", "Makes 12 cookies", "Yield: 8", "4-6 servings" (the lower
/// number) or a bare number. Anything else (such as "1 loaf") gives `nil`,
/// and the user enters the servings.
public enum RecipeYield {
    public struct Parsed: Equatable, Sendable {
        public var servings: Double
        public var isRange: Bool

        public init(servings: Double, isRange: Bool) {
            self.servings = servings
            self.isRange = isRange
        }
    }

    private static let number = #"(\d+(?:[.,]\d+)?)"#
    private static let range = #"(?:\s*(?:-|–|—|to|or)\s*\d+(?:[.,]\d+)?)?"#

    public static func parse(_ text: String) -> Parsed? {
        let text = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let patterns = [
            "^\(number)\(range)$",
            #"(?:serves|serving|servings|yield|yields|makes|portions)\s*:?\s*(?:about\s+|approximately\s+)?"# + number + range,
            "^\(number)\(range)" + #"\s*(?:servings?|portions?|people|persons?)\b"#,
        ]
        for pattern in patterns {
            guard let match = text.range(of: pattern, options: .regularExpression) else { continue }
            let matched = String(text[match])
            guard let first = matched.range(of: number, options: .regularExpression),
                  let value = Double(matched[first].replacingOccurrences(of: ",", with: ".")),
                  value > 0
            else { continue }
            let rest = matched[first.upperBound...]
            let isRange = rest.range(of: #"^\s*(?:-|–|—|to|or)\s*\d"#, options: .regularExpression) != nil
            return Parsed(servings: value, isRange: isRange)
        }
        return nil
    }
}
