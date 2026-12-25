import CoreGraphics
import Foundation
import HealthCore
import HealthStore
import LabelScanning
import SwiftData

/// What an import hands the recipe editor. Nothing here is saved: the user
/// reviews it in the editor, and Save goes through `RecipeStore` as for a
/// recipe typed in.
struct RecipeImport {
    var name: String
    var servings: Double?
    var method: String?
    var sourceLink: String?
    /// The ingredient lines in the recipe's order.
    var rows: [ImportedIngredientRow]
    var notice: RecipeImportNotice
}

/// One imported ingredient line: matched to a food with an amount, or left
/// for the user.
enum ImportedIngredientRow {
    case matched(RecipeIngredientDraft, line: String)
    case unmatched(UnmatchedIngredient)
}

/// An ingredient line the import couldn't match safely. The user chooses
/// its food: `suggestion` in one tap, or another in the picker, starting
/// from `searchQuery`. The parsed amount pre-fills the amount when it fits
/// the chosen food.
struct UnmatchedIngredient: Identifiable {
    let id = UUID()
    /// The line as written.
    var text: String
    var parsed: ParsedIngredientLine
    var searchQuery: String
    /// The food the line is most likely about. Never used without the
    /// user's tap.
    var suggestion: Suggestion?

    /// A suggested food (`IngredientMatcher.suggestion`), with the line's
    /// amount when it fits the food.
    enum Suggestion {
        case food(Food, EntryAmount?)
        /// Copied into the user's foods when the recipe is saved.
        case reference(ReferenceFood, EntryAmount?)
    }

    /// The suggestion, unless its food was deleted since the import.
    var usableSuggestion: Suggestion? {
        if case .food(let food, _) = suggestion, food.modelContext == nil || food.isDeleted { return nil }
        return suggestion
    }
}

extension UnmatchedIngredient.Suggestion {
    /// "Use Lentils, cooked", or "Use Garlic, raw…" when the amount is
    /// still to be entered.
    var title: String {
        let name = switch self {
        case .food(let food, _): food.name
        case .reference(let reference, _): reference.name
        }
        return amountText == nil ? String(localized: "Use \(name)…") : String(localized: "Use \(name)")
    }

    /// The line's amount for the food: "2 cloves · 6 g".
    var amountText: String? {
        switch self {
        case .food(let food, let amount):
            amount?.displayText(basis: food.labelBasis, sizes: food.servingSizes)
        case .reference(let reference, let amount):
            amount?.displayText(basis: reference.labelBasis, sizes: reference.portions)
        }
    }
}

/// What the editor says about an import, above the form.
struct RecipeImportNotice: Equatable {
    var messages: [String]
    /// Whether Settings can fix something (Apple Intelligence turned off).
    var canOpenSettings = false
}

/// Why an import didn't reach the editor, in words for the import sheet.
enum RecipeImportError: LocalizedError, Equatable {
    case page(RecipePageError)
    /// The page has no recipe block, and no ingredient lines could be read.
    case noRecipeOnPage
    /// No ingredient lines could be read from the photos.
    case noRecipeInPhotos

    var errorDescription: String? { message }

    /// The sentence the import sheet shows, with a next step.
    var message: String {
        switch self {
        case .page(let error): error.message
        case .noRecipeOnPage: String(localized: "No recipe found on this page. Some sites build their pages in ways HealthTracker can’t read. Try another link, add photos of the recipe, or start an empty recipe.")
        case .noRecipeInPhotos: String(localized: "No ingredients were found in these photos. Try clearer photos of the ingredient list, or start an empty recipe.")
        }
    }
}

/// Runs a recipe import: downloads the page or reads the photos, then
/// matches the ingredient lines. AI output only ever pre-fills the recipe
/// editor.
@MainActor
enum RecipeImportService {
    /// How the model took part in an import.
    enum ModelStatus: Equatable {
        /// The page's recipe block had everything.
        case notNeeded
        case read
        case unavailable(ScanUnavailableReason)
        case failed
    }

    /// Imports a web page: its recipe block when it has one, else its text
    /// through the on-device model (or the fallback parser).
    static func importLink(_ text: String) async throws(RecipeImportError) -> RecipeImport.Draft {
        let page: RecipePage
        do throws(RecipePageError) {
            page = try await RecipePageLoader.load(text)
        } catch {
            throw .page(error)
        }
        let source = ImportedRecipe.Source.link(page.link)
        // Pages can be megabytes of HTML: parse them off the main actor so
        // the progress view and Cancel stay responsive.
        let html = page.html
        let (block, text, pageTitle) = await Task.detached(priority: .userInitiated) {
            (RecipeBlockReader.recipe(inHTML: html), RecipePageText.visibleText(html: html), RecipePageText.title(html: html))
        }.value
        if var recipe = block, !recipe.ingredients.isEmpty {
            recipe.source = source
            if recipe.method == nil {
                recipe.method = RecipeMethodSplitter.method(in: text)
            }
            return RecipeImport.Draft(recipe: recipe, status: .notNeeded)
        }

        let title = block?.name.nilIfEmpty ?? pageTitle
        let draft = combine(await scanner().read(pageText: text), title: title, source: source)
        guard !draft.recipe.ingredients.isEmpty else { throw .noRecipeOnPage }
        return draft
    }

    /// Imports photos of a recipe, read in the order given.
    static func importPhotos(_ photos: [CGImage]) async throws(RecipeImportError) -> RecipeImport.Draft {
        let scan = await scanner().scan(photos: photos.map(LabelPhoto.init))
        let draft = combine(scan, title: nil, source: .photos(count: photos.count))
        guard !draft.recipe.ingredients.isEmpty else { throw .noRecipeInPhotos }
        return draft
    }

    /// The model's reading with the method split out of the text, or, when
    /// the model couldn't run, what the fallback parser reads in the text.
    private static func combine(_ scan: RecipeScan, title: String?, source: ImportedRecipe.Source) -> RecipeImport.Draft {
        switch scan.outcome {
        case .draft(var recipe, _, _):
            if recipe.name.trimmed.isEmpty { recipe.name = title ?? "" }
            recipe.method = RecipeMethodSplitter.method(in: scan.text)
            recipe.source = source
            return RecipeImport.Draft(recipe: recipe, status: .read)
        case .unavailable(let reason):
            return RecipeImport.Draft(recipe: .fromText(scan.text, title: title, source: source), status: .unavailable(reason))
        case .failed:
            return RecipeImport.Draft(recipe: .fromText(scan.text, title: title, source: source), status: .failed)
        }
    }

    private static func scanner() -> RecipeScanner {
        if LabelScanService.isStubbed {
            return RecipeScanner(models: LabelScanService.scanModels(), pageReader: RecipeImportSamples.StubPageReader())
        }
        return RecipeScanner(models: LabelScanService.scanModels())
    }

    // MARK: Matching

    /// One ingredient line matched off the main actor.
    private struct MatchedLine: Sendable {
        let line: ImportedRecipe.Line
        let parsed: ParsedIngredientLine
        let match: IngredientMatch<CandidateID>
        /// Only for a line the matcher left for the user.
        let suggestion: IngredientSuggestion<CandidateID>?
    }

    /// Matches every ingredient line and writes the editor's notice.
    /// Section headers and lines without food words are dropped. Lines with
    /// no amount ("Salt and pepper, to taste") go to the end of the method:
    /// they add nothing to count, so they shouldn't hold up Save.
    static func makeImport(_ draft: RecipeImport.Draft, in context: ModelContext) async -> RecipeImport {
        let recipe = draft.recipe
        let foods = (try? RecipeStore.candidates(for: nil, in: context)) ?? []
        let byID = Dictionary(foods.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        let own = foods.map { food in
            IngredientCandidate(
                id: CandidateID.food(food.persistentModelID), name: food.name, brand: food.brand,
                basis: food.labelBasis, servingSizes: food.servingSizes, rank: 0, isReference: false
            )
        }
        let copied = ReferenceSearch.copiedIDs(foods)
        let region = Locale.current.region?.identifier
        let parsed = recipe.ingredients.compactMap { line in IngredientLineParser.parse(line.text).map { (line: line, parsed: $0) } }
        let unmeasured = parsed.filter { IngredientMatcher.hasNoAmount($0.parsed) }.map(\.line.text)
        let lines = parsed.filter { !IngredientMatcher.hasNoAmount($0.parsed) }

        // Reference searches run off the main thread: the catalogue is a few
        // megabytes of JSON, decoded on first use.
        let matches = await Task.detached(priority: .userInitiated) {
            let catalogue = ReferenceCatalogue.bundled
            let ranking = ReferenceSource.ranking(forRegion: region)
            return lines.map { line, parsed -> MatchedLine in
                let query = IngredientMatcher.searchQuery(for: parsed)
                let references = (catalogue?.search(query, region: region, limit: 20, excluding: copied) ?? []).map { food in
                    IngredientCandidate(
                        id: CandidateID.reference(food.id), name: food.name, basis: food.labelBasis, servingSizes: food.portions,
                        rank: (ranking.firstIndex(of: food.source) ?? ranking.count) + 1, isReference: true
                    )
                }
                let candidates = own + references
                let match = IngredientMatcher.match(parsed, isUncertain: line.isUncertain, candidates: candidates)
                return MatchedLine(
                    line: line, parsed: parsed, match: match,
                    suggestion: match == .unresolved ? IngredientMatcher.suggestion(for: parsed, candidates: candidates) : nil
                )
            }
        }.value

        let catalogue = await ReferenceSearch.catalogue()
        let rows = matches.map { item -> ImportedIngredientRow in
            let suggestion: UnmatchedIngredient.Suggestion? = switch item.suggestion?.id {
            case .food(let foodID): byID[foodID].map { .food($0, item.suggestion?.amount) }
            case .reference(let referenceID): catalogue?.food(id: referenceID).map { .reference($0, item.suggestion?.amount) }
            case nil: nil
            }
            let unmatched = ImportedIngredientRow.unmatched(UnmatchedIngredient(
                text: item.line.text, parsed: item.parsed, searchQuery: IngredientMatcher.searchQuery(for: item.parsed),
                suggestion: suggestion
            ))
            guard case .resolved(let id, let amount) = item.match else { return unmatched }
            switch id {
            case .food(let foodID):
                guard let food = byID[foodID] else { return unmatched }
                return .matched(RecipeIngredientDraft(food: food, amount: amount), line: item.line.text)
            case .reference(let referenceID):
                guard let reference = catalogue?.food(id: referenceID) else { return unmatched }
                return .matched(RecipeIngredientDraft(reference: reference, amount: amount), line: item.line.text)
            }
        }
        return RecipeImport(
            name: recipe.name,
            servings: recipe.servings,
            method: method(recipe.method, adding: unmeasured),
            sourceLink: recipe.sourceLink,
            rows: rows,
            notice: notice(for: recipe, status: draft.status, rows: rows, unmeasured: unmeasured)
        )
    }

    /// The method with the lines that have no amount as its last paragraph,
    /// as written: "Also: Salt and pepper, to taste; Oil for frying".
    private static func method(_ method: String?, adding unmeasured: [String]) -> String? {
        guard !unmeasured.isEmpty else { return method }
        let also = String(localized: "Also: \(unmeasured.joined(separator: "; "))")
        return [method?.nilIfEmpty, also].compactMap(\.self).joined(separator: "\n\n")
    }

    // MARK: Notice

    static func notice(for recipe: ImportedRecipe, status: ModelStatus, rows: [ImportedIngredientRow], unmeasured: [String]) -> RecipeImportNotice {
        var messages: [String] = []
        var canOpenSettings = false
        switch recipe.source {
        case .link(let link):
            let host = URL(string: link)?.host() ?? link
            messages.append(String(localized: "Imported from \(host). Check everything before you save."))
        case .photos(let count):
            messages.append(count == 1
                ? String(localized: "Read from 1 photo. Check everything before you save.")
                : String(localized: "Read from \(count) photos. Check everything before you save."))
        case nil:
            break
        }
        // Whole sentences, one per case, so each translates on its own
        // (rule 14 in docs/ui-text.md).
        switch status {
        case .notNeeded, .read:
            break
        case .unavailable(.deviceNotEligible):
            messages.append(String(localized: "This device doesn’t support Apple Intelligence, so only lines that start with an amount were read. Add any ingredients that are missing."))
        case .unavailable(.appleIntelligenceNotEnabled):
            messages.append(String(localized: "Apple Intelligence is turned off, so only lines that start with an amount were read. Add any ingredients that are missing. To read whole recipes, turn it on in Settings."))
            canOpenSettings = true
        case .unavailable(.modelNotReady):
            messages.append(String(localized: "Apple Intelligence is still getting ready, so only lines that start with an amount were read. Add any ingredients that are missing."))
        case .unavailable(.other):
            messages.append(String(localized: "Apple Intelligence isn’t available right now, so only lines that start with an amount were read. Add any ingredients that are missing."))
        case .failed:
            messages.append(String(localized: "Apple Intelligence couldn’t read the recipe, so only lines that start with an amount were read. Add any ingredients that are missing."))
        }
        let unmatched = rows.filter { if case .unmatched = $0 { true } else { false } }.count
        if unmatched == 1 {
            messages.append(String(localized: "1 line needs a food. Choose one, or remove the line."))
        } else if unmatched > 1 {
            messages.append(String(localized: "\(unmatched) lines need a food. Choose one for each, or remove the line."))
        }
        if unmeasured.count > 1 {
            messages.append(String(localized: "\(unmeasured.count) lines have no amount, so they’re at the end of Method instead of in the ingredients."))
        } else if let line = unmeasured.first {
            messages.append(String(localized: "“\(line)” has no amount, so it’s at the end of Method instead of in the ingredients."))
        }
        if recipe.yieldIsRange, let servings = recipe.servings {
            messages.append(String(localized: "The recipe says “\(recipe.yield)”, so servings is set to \(servings.formatted()). Change it if you make more."))
        } else if recipe.servings == nil {
            messages.append(String(localized: "The recipe doesn’t say how many servings it makes. Enter them below."))
        }
        if recipe.method == nil {
            messages.append(String(localized: "No method was found. Paste it into Method to keep it with the recipe."))
        }
        return RecipeImportNotice(messages: messages, canOpenSettings: canOpenSettings)
    }
}

extension RecipeImport {
    /// An imported recipe before matching, and how the model took part.
    struct Draft {
        var recipe: ImportedRecipe
        var status: RecipeImportService.ModelStatus
    }
}

/// What an ingredient line may match: one of the user's foods or a
/// reference food.
private enum CandidateID: Hashable, Sendable {
    case food(PersistentIdentifier)
    case reference(String)
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
