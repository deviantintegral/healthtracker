import Foundation
import HealthCore
import PDFKit

/// Why a PDF can't be read as a menu.
enum MenuPDFError: Error, Hashable, Sendable {
    case notAPDF
    /// It needs a password.
    case locked
    /// Almost no text, so a scan or pictures of pages.
    case noText
    /// Over `MenuPDFExtractor.maximumBytes` or `maximumPages`.
    case tooLarge

    /// What the import sheet says, with what to do next.
    var message: String {
        switch self {
        case .notAPDF:
            String(localized: "That file isn’t a PDF. Choose the restaurant’s nutrition PDF.")
        case .locked:
            String(localized: "This PDF is locked with a password. Import an unlocked copy.")
        case .noText:
            String(localized: "This PDF is a scan with no text to read. Try the restaurant’s web page, or use Scan Food with a photo of one food.")
        case .tooLarge:
            String(localized: "This PDF is too large to read. Try the restaurant’s web page instead.")
        }
    }
}

/// Reads a PDF's words and where they sit, for `MenuImportReader`. Nothing is
/// stored and nothing goes over the network.
enum MenuPDFExtractor {
    static let maximumBytes = 20_000_000
    static let maximumPages = 200
    /// A PDF with fewer characters of text than this is taken for a scan.
    private static let minimumCharacters = 20

    /// `document(from:fileName:)` away from the caller's actor: a long PDF
    /// takes a while to read.
    @concurrent
    static func extract(from data: Data, fileName: String?) async throws(MenuPDFError) -> MenuDocument {
        try document(from: data, fileName: fileName)
    }

    /// One run per word, in the order PDFKit gives them, which needn't be
    /// reading order.
    static func document(from data: Data, fileName: String?) throws(MenuPDFError) -> MenuDocument {
        guard data.count <= maximumBytes else { throw .tooLarge }
        guard let pdf = PDFDocument(data: data) else { throw .notAPDF }
        guard !pdf.isLocked else { throw .locked }
        guard pdf.pageCount <= maximumPages else { throw .tooLarge }

        var runs: [PositionedText] = []
        for index in 0..<pdf.pageCount {
            guard let page = pdf.page(at: index) else { continue }
            runs += words(of: page, at: index)
        }
        guard runs.reduce(0, { $0 + $1.text.count }) >= minimumCharacters else { throw .noText }

        let title = pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String
        return MenuDocument(kind: .pdf, runs: runs, hints: MenuNameHints(documentTitle: title, fileName: fileName))
    }

    /// Each word's box comes from a selection of its range in the page's
    /// string. `characterBounds(at:)` drifts from that string, and
    /// `selectionsByLine()` joins some neighbouring cells.
    private static func words(of page: PDFPage, at index: Int) -> [PositionedText] {
        guard let text = page.string else { return [] }
        // PDF page space starts bottom-left and ignores the page's rotation.
        // The transform turns it as the page is shown, from the crop box's
        // own corner; then y is flipped to start at the top.
        let box = page.bounds(for: .cropBox)
        let isUpright = page.rotation.isMultiple(of: 180)
        let shownWidth = isUpright ? box.width : box.height
        let shownHeight = isUpright ? box.height : box.width
        let shownPage = CGRect(x: 0, y: 0, width: shownWidth, height: shownHeight)
        let transform = page.transform(for: .cropBox)

        return text.split(whereSeparator: \.isWhitespace).compactMap { word in
            let range = NSRange(word.startIndex..<word.endIndex, in: text)
            guard let bounds = page.selection(for: range)?.bounds(for: page), !bounds.isEmpty else { return nil }
            let shown = bounds.applying(transform)
            // Text past the page's edge isn't shown, but is in its string.
            guard shown.intersects(shownPage) else { return nil }
            return PositionedText(
                text: String(word), page: index,
                x: shown.minX, y: shownHeight - shown.maxY, width: shown.width, height: shown.height)
        }
    }
}
