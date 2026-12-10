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
            let notice = RecipeImportService.notice(for: recipe, status: status, rows: [])
            #expect(notice.messages.count == 1, "\(status)")
            let message = try #require(notice.messages.first)
            #expect(message.first?.isUppercase == true, "\(message)")
            #expect(message.contains("so only lines that start with an amount were read. Add any ingredients that are missing."), "\(message)")
            #expect(notice.canOpenSettings == (status == .unavailable(.appleIntelligenceNotEnabled)), "\(status)")
        }
    }
}
