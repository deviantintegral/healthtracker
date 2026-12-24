import Foundation
import HealthCore
import Testing
@testable import HealthTracker

/// Outside the suite, whose own trait can't refer to its members.
private enum MenuEvaluation {
    static let folderPath = ProcessInfo.processInfo.environment["MENU_IMPORT_EVALUATION"].flatMap { $0.isEmpty ? nil : $0 }
}

/// Reads real restaurants' files and links and reports what the import finds.
/// It measures and never fails on a result, and CI doesn't run it: it needs a
/// folder of downloaded files, which are never committed, and the network.
///
/// `MENU_IMPORT_EVALUATION` names the folder. It holds PDFs and, optionally, a
/// `links.txt` with a link on each line. The app is sandboxed on macOS, so the
/// folder has to be in its container: a relative path starts there. With
/// `xcodebuild`, set `TEST_RUNNER_MENU_IMPORT_EVALUATION`.
///
/// It prints a Markdown table, and writes to the folder's `output` folder, per
/// source, every food as tab-separated text (`.tsv`), to check against the
/// source, and the positioned text the reader was given (`.json`), to repeat a
/// reading without the source.
@MainActor
@Suite(.enabled(if: MenuEvaluation.folderPath != nil, "Set MENU_IMPORT_EVALUATION to a folder of menus"))
struct MenuImportEvaluationTests {
    private let files = FileManager.default

    @Test func reportsWhatRealMenusRead() async throws {
        let path = try #require(MenuEvaluation.folderPath)
        let folder = URL(filePath: path, directoryHint: .isDirectory, relativeTo: .homeDirectory).absoluteURL
        let output = folder.appending(path: "output", directoryHint: .isDirectory)
        try files.createDirectory(at: output, withIntermediateDirectories: true)

        var lines = [
            "| Source | Pages | Foods | Columns read | Columns not read | Flagged | Error |",
            "| --- | --- | --- | --- | --- | --- | --- |",
        ]
        let pdfs = try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension.lowercased() == "pdf" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        for pdf in pdfs {
            let name = pdf.lastPathComponent
            do {
                let document = try await MenuPDFExtractor.extract(from: Data(contentsOf: pdf), fileName: name)
                lines.append(try report(document, source: name, to: output))
            } catch {
                lines.append(Self.row(name, error: "\(error)"))
            }
        }
        for link in try links(in: folder) {
            do {
                lines.append(try report(await MenuPageLoader.load(link), source: link, to: output))
            } catch {
                lines.append(Self.row(link, error: "\(error)"))
            }
        }
        let table = lines.joined(separator: "\n") + "\n"
        try Data(table.utf8).write(to: output.appending(path: "table.md"))
        print(table)
    }

    private func links(in folder: URL) throws -> [String] {
        let list = folder.appending(path: "links.txt")
        guard files.fileExists(atPath: list.path()) else { return [] }
        return try String(contentsOf: list, encoding: .utf8)
            .split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Writes what was read and returns the source's row of the table.
    private func report(_ document: MenuDocument, source: String, to output: URL) throws -> String {
        let name = source.replacing(/[^A-Za-z0-9.]+/, with: "-")
        try JSONEncoder().encode(document).write(to: output.appending(path: name + ".json"))

        let pages = Set(document.runs.map(\.page)).count
        let draft: MenuDraft
        do {
            draft = try MenuImportReader.read(document)
        } catch {
            return Self.row(source, pages: pages, error: "\(error)")
        }
        // What the preview would ask the user to check.
        let toCheck = MenuPreview(draft: draft).toCheck
        try Data(Self.foods(draft, toCheck).utf8).write(to: output.appending(path: name + ".tsv"))

        let columns = draft.tables.flatMap(\.columns)
        let unread = Set(columns.filter { $0.role == .notUsed }.map(\.headerText)).sorted()
        return Self.row(
            source, pages: pages, foods: draft.items.count,
            read: Set(columns.filter { $0.role != .notUsed }.map(\.role)).count,
            unread: unread, flagged: toCheck.count)
    }

    private static func row(
        _ source: String, pages: Int? = nil, foods: Int = 0, read: Int = 0, unread: [String] = [], flagged: Int = 0,
        error: String = ""
    ) -> String {
        let headers = unread.isEmpty ? "" : ": " + unread.map { $0.isEmpty ? "(no header)" : $0 }.joined(separator: "; ")
        let cells = [
            source, pages.map(String.init) ?? "", "\(foods)", "\(read)", "\(unread.count)\(headers)", "\(flagged)", error,
        ]
        return "| " + cells.map { $0.replacing("|", with: "\\|") }.joined(separator: " | ") + " |"
    }

    /// A line per food: heading, name, serving, nutrients in the app's units,
    /// and what was flagged.
    private static func foods(_ draft: MenuDraft, _ toCheck: [MenuPreview.Check]) -> String {
        let checks = Dictionary(uniqueKeysWithValues: toCheck.map { ($0.item.key, $0.flags) })
        let nutrients = Nutrient.allCases.filter { nutrient in draft.items.contains { $0.nutrients[nutrient] != nil } }
        var lines = [["heading", "name", "serving"] + nutrients.map(\.rawValue) + ["flags"]]
        for item in draft.items {
            let flags = (checks[item.key] ?? [])
                .map { MenuPreview.reason(for: $0, energyUnit: .kilocalories, locale: Locale(identifier: "en_CA")) }
            lines.append(
                [item.section ?? "", item.name, item.servingText ?? ""]
                    + nutrients.map { nutrient in item.nutrients[nutrient].map { "\($0)" } ?? "" }
                    + [flags.joined(separator: " ")])
        }
        return lines.map { $0.joined(separator: "\t") + "\n" }.joined()
    }
}
