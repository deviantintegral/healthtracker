import Foundation

/// Why a document couldn't be read as a menu.
public enum MenuReadError: Error, Hashable, Sendable {
    /// Neither a nutrition table nor a nutrient list was found.
    case noNutritionFound
    /// There are tables, but none states energy.
    case noEnergyColumn
}

/// Reads a restaurant's document into a draft to review.
public enum MenuImportReader {
    public static func read(_ document: MenuDocument) throws(MenuReadError) -> MenuDraft {
        let tables = MenuTableReader.tables(in: document)
        let lists = tables.isEmpty ? MenuNutrientListReader.items(in: document) : []
        if tables.isEmpty {
            if lists.isEmpty { throw .noNutritionFound }
        } else if !tables.contains(where: { $0.columns.contains { $0.role == .nutrient(.energy) } }) {
            throw .noEnergyColumn
        }
        return MenuDraft(suggestedName: suggestedName(document.hints), tables: tables, listItems: lists)
    }

    // MARK: - The restaurant's name

    private static func suggestedName(_ hints: MenuNameHints) -> String {
        let candidates = [
            hints.documentTitle.flatMap(title), hints.fileName.map(name(fromFile:)),
            hints.pageTitle.map(name(fromPage:)), hints.host.map(name(fromHost:)),
        ]
        return candidates.compactMap { $0 }.first { !$0.isEmpty } ?? ""
    }

    private static let genericWords: Set<String> = ["nutrition", "nutritional", "guide", "information", "menu"]

    /// The document's title, unless it looks like a file's name or says
    /// nothing about who it's from.
    private static func title(_ text: String) -> String? {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = title.lowercased()
        let isFile = lower.contains("_") || lower.hasPrefix("microsoft ")
            || lower.contains(/\.(pdf|docx?|xlsx?|pptx?|indd)$/)
        let isGeneric = foldedWords(title).allSatisfy { $0 == "untitled" || isFiller($0) }
        return isFile || isGeneric ? nil : title
    }

    private static func isFiller(_ word: String) -> Bool {
        genericWords.contains(word.lowercased()) || word.wholeMatch(of: /(19|20)\d\d/) != nil
    }

    private static func name(fromFile file: String) -> String {
        file.replacing(/\.[A-Za-z0-9]{1,4}$/, with: "")
            .split { $0.isWhitespace || "-_.+".contains($0) }
            .map(String.init)
            .filter { !isFiller($0) }
            .joined(separator: " ")
    }

    private static func name(fromPage title: String) -> String {
        let end = [" | ", " - ", " – "].compactMap { title.range(of: $0)?.lowerBound }.min()
        return String(title[..<(end ?? title.endIndex)]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "www.example.ca" reads "Example".
    private static func name(fromHost host: String) -> String {
        var labels = host.lowercased().split(separator: ".").map(String.init)
        if labels.first == "www" { labels.removeFirst() }
        if labels.count > 1 { labels.removeLast() }
        // As in "example.co.uk".
        if labels.count > 1, let last = labels.last, ["co", "com"].contains(last) { labels.removeLast() }
        guard let name = labels.last else { return "" }
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}
