import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// A decoded recipe file waiting for the user's review.
struct SharedRecipeImport: Identifiable {
    let id = UUID()
    /// The file. Released (an iOS Inbox copy is deleted) when the review
    /// closes.
    let url: URL
    let plan: RecipeImportPlan
}

/// A message for a recipe file that can't be imported.
struct RecipeImportFailure: Identifiable, Error {
    let id = UUID()
    let url: URL
    let message: String
    /// Whether another file could work, so the alert offers Choose Another
    /// File…: the file couldn’t be read, isn’t a recipe, or is damaged or
    /// too large. Not for a backup or a newer version's recipe, whose
    /// message already names the next step.
    var offersAnotherFile = false
}

enum RecipeImportFile {
    /// Reads, decodes and plans the file at `url`: the review to show, or
    /// the message saying why it can't be imported. Nothing is written.
    @MainActor
    static func load(_ url: URL, in context: ModelContext) -> Result<SharedRecipeImport, RecipeImportFailure> {
        func failure(_ message: String, offersAnotherFile: Bool) -> Result<SharedRecipeImport, RecipeImportFailure> {
            .failure(RecipeImportFailure(url: url, message: message, offersAnotherFile: offersAnotherFile))
        }
        let data: Data
        do {
            data = try BackupFiles.read(url)
        } catch {
            return failure(String(localized: "HealthTracker couldn’t read “\(url.lastPathComponent)”. If it’s in iCloud Drive, make sure it has downloaded, then try again."), offersAnotherFile: true)
        }
        do {
            let recipe = try SharedRecipeCodec.decode(data)
            return .success(SharedRecipeImport(url: url, plan: RecipeShareImporter.plan(for: recipe, in: context)))
        } catch {
            return failure(error.message, offersAnotherFile: error.offersAnotherFile)
        }
    }
}

extension SharedRecipeError {
    /// Whether choosing another recipe file could help.
    var offersAnotherFile: Bool {
        switch self {
        case .notARecipe, .damaged, .tooLarge: true
        case .isBackup, .newerVersion: false
        }
    }

    /// What to tell the user, and what to do next.
    var message: String {
        switch self {
        case .notARecipe: String(localized: "This file isn’t a HealthTracker recipe.")
        case .isBackup: String(localized: "This is a HealthTracker backup. To use it, choose Restore from Backup…")
        case .damaged: String(localized: "The recipe file is damaged, so nothing was imported.")
        case .newerVersion: String(localized: "This recipe was shared from a newer version of HealthTracker. Update the app to import it.")
        case .tooLarge: String(localized: "This file is too large to be a HealthTracker recipe.")
        }
    }
}

/// The review of a shared recipe before it is imported: its nutrition as it
/// will be saved, and what happens to each recipe and food in the file.
/// Nothing is written until Import, and then as one undoable change.
struct RecipeImportReviewSheet: View {
    let shared: SharedRecipeImport
    /// Called after a successful import, with the new recipe.
    let imported: (Food) -> Void
    /// Called with the user's own recipe of the same name, to open it
    /// instead of importing. Nothing has been written.
    let openExisting: (Food) -> Void
    /// The window's undo manager. A sheet's own is another window's on the
    /// Mac, which Edit > Undo in the main window doesn't reach.
    private let windowUndoManager: UndoManager?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var sheetUndoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    /// File ids of the foods whose suggested match the user chose.
    @State private var chosen = Set<String>()
    /// The shared recipe's name as it will be saved.
    @State private var name: String
    @State private var failure: String?

    init(shared: SharedRecipeImport, undoManager: UndoManager? = nil, imported: @escaping (Food) -> Void, openExisting: @escaping (Food) -> Void) {
        self.shared = shared
        self.windowUndoManager = undoManager
        self.imported = imported
        self.openExisting = openExisting
        _name = State(initialValue: shared.plan.suggestedName)
    }

    private var undoManager: UndoManager? { windowUndoManager ?? sheetUndoManager }

    private var plan: RecipeImportPlan { shared.plan }
    private var root: HealthBackup.Food? { plan.recipe.root }

    var body: some View {
        NavigationStack {
            Form {
                summary
                nutrition
                recipes
                if !plan.foods.isEmpty {
                    foods
                }
            }
            .formStyle(.grouped)
            .accessibilityIdentifier("recipe-import-review")
            .navigationTitle("Import Recipe")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton(identifier: "import-recipe-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") { importRecipe() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(name.trimmed.isEmpty)
                        .accessibilityIdentifier("import-recipe-confirm")
                }
            }
        }
        // The file is still there, so an untouched review closes at once.
        .guardsUnsavedChanges(!chosen.isEmpty || name != plan.suggestedName, title: String(localized: "Discard this import?"))
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 520)
        #endif
        .onDisappear { OpenedFiles.release(shared.url) }
        .alert(
            "Can’t Import Recipe",
            isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } }),
            presenting: failure
        ) { _ in
            Button("OK") {}
                .accessibilityIdentifier("import-recipe-error-ok")
        } message: { message in
            Text(message)
        }
    }

    // MARK: Sections

    private var summary: some View {
        Section {
            HStack(spacing: 12) {
                if let thumbnail = root?.thumbnail {
                    FoodThumbnail(data: thumbnail, name: root?.name ?? "", label: "Recipe photo", identifierPrefix: "import-recipe-photo")
                }
                TextField("Name", text: $name)
                    .accessibilityIdentifier("import-recipe-name")
            }
            if let servings = root?.recipeServings {
                Text(servings == 1 ? String(localized: "Makes 1 serving") : String(localized: "Makes \(servings.formatted()) servings"))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("import-recipe-servings")
            }
            if let existing = plan.root?.existing, let fileName = plan.root?.name {
                Text("You already have a recipe named \(fileName).")
                    .accessibilityIdentifier("import-recipe-name-in-use")
                Button("Open Your Recipe") { openExisting(existing) }
                    .accessibilityHint("Closes this review without importing")
                    .accessibilityIdentifier("import-recipe-open-existing")
            }
        } footer: {
            if name.trimmed.isEmpty {
                Text("Give the recipe a name.")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("import-recipe-needs-name")
            } else if plan.root?.existing != nil {
                Text("Importing adds a new recipe and leaves yours as it is.")
            }
        }
    }

    @ViewBuilder
    private var nutrition: some View {
        if let calculation = plan.preview(usingSuggestions: chosen) {
            let perServing = calculation.perServing
            Section {
                LabeledContent("Energy") {
                    Text(prefix(.energy, calculation) + (perServing[.energy].map { energyUnit.format(kilocalories: $0) } ?? String(localized: "Unknown")))
                        .accessibilityIdentifier("import-recipe-energy")
                }
                ForEach(perServing.knownNutrients.filter { $0 != .energy }) { nutrient in
                    LabeledContent {
                        Text(prefix(nutrient, calculation) + nutrient.format(perServing[nutrient] ?? 0))
                    } label: {
                        Text(nutrient.name)
                            .padding(.leading, CGFloat(nutrient.labelIndent) * 12)
                    }
                }
            } header: {
                Text("Nutrition per Serving")
            } footer: {
                Text(calculation.incomplete.isEmpty
                    ? "Calculated from the foods that will be used."
                    : "Calculated from the foods that will be used. ≥ means some ingredients don’t list that nutrient, so the recipe has at least this much.")
            }
        }
    }

    private func prefix(_ nutrient: Nutrient, _ calculation: RecipeCalculation) -> String {
        calculation.incomplete.contains(nutrient) ? "≥ " : ""
    }

    private var recipes: some View {
        Section {
            ForEach(plan.recipes) { recipe in
                VStack(alignment: .leading, spacing: 2) {
                    // The shared recipe by the name it will have.
                    Text(recipe.id == plan.root?.id && !name.trimmed.isEmpty ? name.trimmed : recipe.name)
                    Text("New recipe")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    // The shared recipe's is above, with its name.
                    if recipe.nameInUse, recipe.id != plan.root?.id {
                        Text("You already have a recipe named \(recipe.name).")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("import-recipe-name-in-use-\(recipe.name)")
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("import-recipe-row-\(recipe.name)")
            }
        } header: {
            Text("Recipes")
        }
    }

    private var foods: some View {
        Section {
            ForEach(plan.foods) { planned in
                FoodChoiceRow(planned: planned, choice: choice(for: planned.id))
                    .accessibilityIdentifier("import-food-\(planned.name)")
            }
        } header: {
            Text("Foods")
        } footer: {
            Text("A food is added as new unless you choose one of your own.")
        }
    }

    private func choice(for id: String) -> Binding<Bool> {
        Binding(
            get: { chosen.contains(id) },
            set: { if $0 { chosen.insert(id) } else { chosen.remove(id) } }
        )
    }

    // MARK: Import

    private func importRecipe() {
        do {
            let recipe = try RecipeShareImporter.importRecipe(plan, usingSuggestions: chosen, name: name, in: modelContext, undoManager: undoManager)
            undoManager?.setActionName(String(localized: "Import Recipe"))
            dismiss()
            imported(recipe)
        } catch {
            failure = String(localized: "Nothing was imported. A food in the recipe changed after this review opened, or the recipe couldn’t be saved. Close this and open the file again.")
        }
    }
}

/// One food in the file: what will be used for it.
private struct FoodChoiceRow: View {
    let planned: RecipeImportPlan.PlannedFood
    /// Whether the user's suggested food is used (suggestions only).
    @Binding var choice: Bool

    var body: some View {
        switch planned.outcome {
        case .reference(let reference, let copy):
            row(detail: String(localized: "Uses your food"), subject: copy?.name ?? reference.name)
        case .barcode(let food):
            row(detail: String(localized: "Uses your food"), subject: food.name)
        case .suggestion(let match):
            VStack(alignment: .leading, spacing: 6) {
                Text(planned.name)
                Text("Possible match: \(match.food.name). \(match.reasons.explanation)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Picker("Use", selection: $choice) {
                    Text("Add as New").tag(false)
                    Text("Use My Food").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityLabel(Text("What to use for \(planned.name)"))
                .accessibilityValue(choice ? String(localized: "Use My Food, \(match.food.name)") : String(localized: "Add as New"))
                .accessibilityIdentifier("import-food-choice-\(planned.name)")
            }
        case .new:
            row(detail: String(localized: "New food"), subject: nil)
        }
    }

    private func row(detail: String, subject: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(planned.name)
            Text(subject.map { "\(detail): \($0)" } ?? detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
