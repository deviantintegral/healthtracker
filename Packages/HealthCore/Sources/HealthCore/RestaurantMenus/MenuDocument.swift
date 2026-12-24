/// A restaurant's nutrition PDF or web page as positioned text: what both
/// extractors produce and the menu rules read.
public struct MenuDocument: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Hashable, Sendable {
        case pdf
        case webPage
    }

    public var kind: Kind
    /// The text runs, in the order the source gives them, which needn't be
    /// reading order.
    public var runs: [PositionedText]
    public var hints: MenuNameHints

    public init(kind: Kind, runs: [PositionedText], hints: MenuNameHints = MenuNameHints()) {
        self.kind = kind
        self.runs = runs
        self.hints = hints
    }
}

/// What a source says about itself, for suggesting the restaurant's name.
public struct MenuNameHints: Codable, Hashable, Sendable {
    /// The PDF's own title.
    public var documentTitle: String?
    public var fileName: String?
    /// The web page's title.
    public var pageTitle: String?
    /// The web page's host, such as "example.com".
    public var host: String?

    public init(documentTitle: String? = nil, fileName: String? = nil, pageTitle: String? = nil, host: String? = nil) {
        self.documentTitle = documentTitle
        self.fileName = fileName
        self.pageTitle = pageTitle
        self.host = host
    }
}
