#if DEBUG
import HealthCore
import HealthStore
import SwiftData

/// A made-up restaurant's menu, for SwiftUI previews and tests. It goes
/// through the real reader, as an imported file does.
@MainActor
enum RestaurantImportPreviewSamples {
    /// - Parameters:
    ///   - extraColumn: adds a column no rule names.
    ///   - guessed: takes that column as a suggestion of Fibre.
    ///   - flagged: gives one food energy that doesn't match its macros.
    static func draft(extraColumn: Bool = false, guessed: Bool = false, flagged: Bool = false) -> MenuDraft {
        var rows = [
            ["Item", "Serving Size", "Calories", "Fat (g)", "Carbohydrate (g)", "Protein (g)", "Roughage (g)"],
            ["Starters"],
            ["Roasted Tomato Soup", "300 g", "210", "9", "27", "6", "4"],
            ["Warm Pretzel with Grainy Mustard", "140 g", "390", "6", "72", "11", "3"],
            ["Mains"],
            ["Grilled Chicken Club", "285 g", "640", "28", "55", "42", "4"],
            ["Mushroom Barley Bowl", "410 g", flagged ? "120" : "560", "18", "82", "17", "12"],
        ]
        if !extraColumn {
            rows = rows.map { Array($0.prefix(6)) }
        }
        let lefts: [Double] = [40, 230, 300, 350, 400, 470, 530]
        var runs: [PositionedText] = []
        for (line, row) in rows.enumerated() {
            for (column, text) in row.enumerated() {
                runs.append(
                    PositionedText(
                        text: text, x: lefts[column], y: 100 + Double(line) * 20,
                        width: Double(text.count) * 3.5, height: 10))
            }
        }
        let hints = MenuNameHints(documentTitle: "Juniper Lane Grill")
        guard var draft = try? MenuImportReader.read(MenuDocument(kind: .pdf, runs: runs, hints: hints)) else {
            preconditionFailure("The sample menu no longer reads")
        }
        if guessed {
            draft.applySuggestion(.dietaryFiber, forHeader: "Roughage (g)")
        }
        return draft
    }

    /// An in-memory store that already has the sample restaurant.
    static func containerWithSavedMenu() -> ModelContainer {
        let container = AppStore.makeContainer(.inMemory)
        _ = try? RestaurantMenuStore.save(
            name: "Juniper Lane Grill", items: draft().items, source: .file(name: "juniper-lane.pdf"),
            in: container.mainContext)
        return container
    }
}
#endif
