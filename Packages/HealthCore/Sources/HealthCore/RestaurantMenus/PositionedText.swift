/// A run of text and where it sits on a page, as a PDF or a rendered web
/// page draws it.
///
/// The origin is the page's top-left corner and `y` grows downward. Units are
/// the source's own (points for a PDF, CSS pixels for a web page), so only
/// compare runs of the same document.
public struct PositionedText: Codable, Hashable, Sendable {
    public var text: String
    /// Zero-based page number; a web page is one page.
    public var page: Int
    /// The run's left edge.
    public var x: Double
    /// The run's top edge.
    public var y: Double
    public var width: Double
    public var height: Double

    public init(text: String, page: Int = 0, x: Double, y: Double, width: Double, height: Double) {
        self.text = text
        self.page = page
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}
