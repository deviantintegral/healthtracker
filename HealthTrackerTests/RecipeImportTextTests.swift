import HealthCore
import LabelScanning
import Testing
@testable import HealthTracker

/// The recipe import's notices and errors, as the import sheet shows them
/// (`docs/ui-text.md`).
@MainActor
struct RecipeImportTextTests {
    private let recipe = ImportedRecipe(name: "Soup", yield: "4 servings", ingredients: [], method: "Simmer.")

    /// Each fallback reason is its own whole sentences, not a fragment
    /// joined to a shared tail (rule 14), and only "turned off" offers
    /// Settings.
    @Test func fallbackNoticesAreWholeSentences() throws {
        let statuses: [RecipeImportService.ModelStatus] = [
            .unavailable(.deviceNotEligible),
            .unavailable(.appleIntelligenceNotEnabled),
            .unavailable(.modelNotReady),
            .unavailable(.other),
            .failed,
        ]
        for status in statuses {
            let notice = RecipeImportService.notice(for: recipe, status: status, rows: [], unmeasured: [])
            #expect(notice.messages.count == 1, "\(status)")
            let message = try #require(notice.messages.first)
            #expect(message.first?.isUppercase == true, "\(message)")
            #expect(message.contains("so only lines that start with an amount were read. Add any ingredients that are missing."), "\(message)")
            #expect(notice.canOpenSettings == (status == .unavailable(.appleIntelligenceNotEnabled)), "\(status)")
        }
    }

    /// Lines moved to the method are named when there is one, else counted.
    @Test func linesWithNoAmountAreExplained() {
        func last(_ lines: [String]) -> String? {
            RecipeImportService.notice(for: recipe, status: .read, rows: [], unmeasured: lines).messages.last
        }
        #expect(last([]) == nil)
        #expect(last(["Salt, to taste"]) == "“Salt, to taste” has no amount, so it’s at the end of Method instead of in the ingredients.")
        #expect(last(["Salt, to taste", "Oil for frying"]) == "2 lines have no amount, so they’re at the end of Method instead of in the ingredients.")
    }

    /// An unexpected download error shows a plain sentence with a next
    /// step, never the system's own text (rules 6 and 8).
    @Test func unexpectedPageErrorsArePlain() {
        let error = RecipeImportError.page(.other)
        #expect(error.message == "The page couldn’t be downloaded. Check the link and try again, or add photos of the recipe instead.")
        #expect(error.localizedDescription == error.message)
    }
}
