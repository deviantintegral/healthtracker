import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// Reads sheets from an unzipped `.xlsx` workbook: just enough of
/// SpreadsheetML to get each cell's text (shared strings, inline strings
/// and numbers as stored).
public struct Workbook {
    private let directory: URL
    private let sharedStrings: [String]
    private let sheetPaths: [String: String]

    /// - Parameter directory: where the workbook was unzipped.
    public init(directory: URL) throws {
        self.directory = directory
        let stringsURL = directory.appendingPathComponent("xl/sharedStrings.xml")
        sharedStrings = FileManager.default.fileExists(atPath: stringsURL.path)
            ? try SharedStringsParser.parse(Data(contentsOf: stringsURL))
            : []
        let relationships = try RelationshipsParser.parse(Data(contentsOf: directory.appendingPathComponent("xl/_rels/workbook.xml.rels")))
        let sheets = try SheetListParser.parse(Data(contentsOf: directory.appendingPathComponent("xl/workbook.xml")))
        var paths: [String: String] = [:]
        for (name, relationshipID) in sheets {
            guard let target = relationships[relationshipID] else { continue }
            paths[name] = target.hasPrefix("/") ? String(target.dropFirst()) : "xl/\(target)"
        }
        sheetPaths = paths
    }

    /// The sheet's rows in order, each a map from column letters ("A",
    /// "AB") to the cell's text. Empty cells are absent.
    public func rows(ofSheet name: String) throws -> [[String: String]] {
        guard let path = sheetPaths[name] else { throw SourceError.missingSheet(name) }
        return try SheetParser.parse(Data(contentsOf: directory.appendingPathComponent(path)), sharedStrings: sharedStrings)
    }
}

/// Runs `delegate` over `data`. Each parser below declares its own
/// `XMLParserDelegate` conformance: on Linux, delegate methods declared
/// only in a subclass of a conforming class are never called.
private func parseXML(_ data: Data, with delegate: some XMLParserDelegate) throws {
    let parser = XMLParser(data: data)
    parser.delegate = delegate
    guard parser.parse() else { throw parser.parserError ?? SourceError.badValue("XML") }
}

private final class SharedStringsParser: NSObject, XMLParserDelegate {
    private var strings: [String] = []
    private var current: String?
    private var inText = false
    /// Inside a phonetic run, whose text isn't part of the string.
    private var inPhonetic = false

    static func parse(_ data: Data) throws -> [String] {
        let parser = SharedStringsParser()
        try parseXML(data, with: parser)
        return parser.strings
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        switch element {
        case "si": current = ""
        case "t": inText = !inPhonetic
        case "rPh": inPhonetic = true
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inText { current? += string }
    }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        switch element {
        case "si":
            strings.append(current ?? "")
            current = nil
        case "t": inText = false
        case "rPh": inPhonetic = false
        default: break
        }
    }
}

private final class RelationshipsParser: NSObject, XMLParserDelegate {
    private var targets: [String: String] = [:]

    static func parse(_ data: Data) throws -> [String: String] {
        let parser = RelationshipsParser()
        try parseXML(data, with: parser)
        return parser.targets
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        if element == "Relationship", let id = attributes["Id"], let target = attributes["Target"] {
            targets[id] = target
        }
    }
}

private final class SheetListParser: NSObject, XMLParserDelegate {
    private var sheets: [(String, String)] = []

    static func parse(_ data: Data) throws -> [(name: String, relationshipID: String)] {
        let parser = SheetListParser()
        try parseXML(data, with: parser)
        return parser.sheets
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        if element == "sheet", let name = attributes["name"], let id = attributes["r:id"] {
            sheets.append((name, id))
        }
    }
}

private final class SheetParser: NSObject, XMLParserDelegate {
    private let sharedStrings: [String]
    private var rows: [[String: String]] = []
    private var row: [String: String] = [:]
    private var column: String?
    private var type: String?
    private var text: String?
    private var capturing = false

    init(sharedStrings: [String]) {
        self.sharedStrings = sharedStrings
    }

    static func parse(_ data: Data, sharedStrings: [String]) throws -> [[String: String]] {
        let parser = SheetParser(sharedStrings: sharedStrings)
        try parseXML(data, with: parser)
        return parser.rows
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        switch element {
        case "row":
            row = [:]
        case "c":
            column = attributes["r"].map { String($0.prefix { $0.isLetter }) }
            type = attributes["t"]
            text = nil
        case "v", "t":
            capturing = true
            text = text ?? ""
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if capturing { text? += string }
    }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        switch element {
        case "v", "t":
            capturing = false
        case "c":
            if let column, let text {
                if type == "s" {
                    if let index = Int(text), sharedStrings.indices.contains(index) { row[column] = sharedStrings[index] }
                } else {
                    row[column] = text
                }
            }
            column = nil
        case "row":
            rows.append(row)
        default:
            break
        }
    }
}
