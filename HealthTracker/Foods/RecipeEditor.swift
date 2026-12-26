import HealthCore
import HealthStore
import LabelScanning
import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Creates or edits a recipe: its name, servings, optional cooked weight and
/// ingredients, with a live summary of nutrition per serving, then its photo
/// and rating, method and source. Nothing is written until Save, which goes through `RecipeStore` as one undoable
/// change, recalculating every recipe that contains this one.
struct RecipeEditor: View {
    /// `nil` for a new recipe.
    let recipe: Food?
    /// The presenting window's undo manager, which records Save. A sheet's
    /// own may not be its window's on macOS, and ⌘Z in the window must undo
    /// the save.
    var windowUndoManager: UndoManager?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var sheetUndoManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    @State private var name: String
    @State private var servings: Double?
    @State private var cookedWeightGrams: Double?
    @State private var ingredients: [RecipeIngredientDraft]
    @State private var path: [RecipeRoute] = []
    @State private var containsLoop = false
    @State private var saveError: RecipeSaveError?
    @State private var method: String
    @State private var sourceLink: String
    /// An import being reviewed (`RecipeImportReview`).
    @State private var review: RecipeImportReview
    /// Asking whether to remove every line that needs a food, and how many
    /// there were: the question still shows the number as it closes.
    @State private var confirmingRemoveAll = false
    @State private var linesToRemove = 0

    /// The dish's photo as it will be stored: a JPEG thumbnail.
    @State private var photo: Data?
    @State private var rating: Int?
    @State private var photoMessage: String?
    /// The photo being shown full size in Quick Look.
    @State private var photoPreview: PhotoPreviewRequest?
    @State private var cameraShown = false
    /// Whether Take Photo is offered: a camera is available, or stub mode.
    #if os(iOS)
    @State private var canTakePhoto = UIImagePickerController.isSourceTypeAvailable(.camera) || LabelScanService.isStubbed
    #else
    @State private var canTakePhoto = LabelScanService.isStubbed
    #endif
    /// The camera's photo, held until the camera has finished closing.
    @State private var capturedPhoto: CGImage?
    @State private var photosPickerShown = false
    @State private var pickerItem: PhotosPickerItem?
    /// The Photos item still loading. A newer choice or Remove drops it, so
    /// a slow load can't overwrite a later photo.
    @State private var photosLoad: UUID?
    @State private var fileImporterShown = false
    /// A meal's foods to start a new recipe from (Save as Recipe…).
    private let start: RecipeStart?
    /// Whether the editor opened with unsaved work (an import, or a meal's
    /// foods), so Cancel asks even before an edit.
    private let startsDirty: Bool
    /// The form as it opened, for the unsaved-changes guard.
    @State private var openedState: RecipeFormState
    /// The name field's selection: all of a meal's default name, so typing
    /// replaces it.
    @State private var nameSelection: TextSelection?
    @FocusState private var nameFocused: Bool
    /// Whether the meal's name suggestion was asked for. The editor's task
    /// runs again when the view reappears (after the camera on iOS); the
    /// model is asked once.
    @State private var nameSuggestionAsked = false

    /// - Parameters:
    ///   - imported: a recipe imported from a link or photos, to start a
    ///     new recipe from. Nothing is saved until Save.
    ///   - start: a meal's foods to start a new recipe from, with no
    ///     import review. Nothing is saved until Save.
    init(recipe: Food?, imported: RecipeImport? = nil, start: RecipeStart? = nil, undoManager: UndoManager? = nil) {
        self.recipe = recipe
        self.windowUndoManager = undoManager
        self.start = start
        // An empty recipe makes 1 serving until the user says otherwise, so
        // it can be saved from its first ingredient. An import that doesn't
        // say leaves them for the user to enter.
        let startServings: Double? = recipe == nil && imported == nil && start == nil ? 1 : nil
        // The presenter re-creates this view while it's open. Reading the
        // photo of a recipe deleted meanwhile crashes, and the form keeps
        // the values it opened with anyway.
        let recipe = recipe.flatMap { $0.modelContext?.liveModel(of: $0) }
        let review = RecipeImportReview.start(imported)
        let opened = RecipeFormState(
            name: recipe?.name ?? imported?.name ?? start?.name ?? "",
            servings: recipe?.recipeServings ?? imported?.servings ?? start?.servings ?? startServings,
            cookedWeightGrams: recipe?.recipeCookedWeightGrams,
            ingredients: recipe?.sortedIngredients.map(RecipeIngredientDraft.init) ?? start?.ingredients ?? review.ingredients,
            method: recipe?.recipeMethod ?? imported?.method ?? "",
            sourceLink: recipe?.recipeSourceURL ?? imported?.sourceLink ?? "",
            photo: recipe?.thumbnailData,
            rating: RecipeRating.normalized(recipe?.rating)
        )
        _photo = State(initialValue: opened.photo)
        _rating = State(initialValue: opened.rating)
        _name = State(initialValue: opened.name)
        _servings = State(initialValue: opened.servings)
        _cookedWeightGrams = State(initialValue: opened.cookedWeightGrams)
        _ingredients = State(initialValue: opened.drafts)
        _method = State(initialValue: opened.method)
        _sourceLink = State(initialValue: opened.sourceLink)
        _review = State(initialValue: review.review)
        startsDirty = imported != nil || start != nil
        _openedState = State(initialValue: opened)
    }

    /// The form as it is now, to compare with `openedState`.
    private var formState: RecipeFormState {
        RecipeFormState(
            name: name,
            servings: servings,
            cookedWeightGrams: cookedWeightGrams,
            ingredients: ingredients,
            method: method,
            sourceLink: sourceLink,
            photo: photo,
            rating: rating
        )
    }

    /// Whether Cancel would lose anything: an import or a meal's foods, or
    /// any change since the editor opened. Unlike `hasUnsavedChanges`, a
    /// blank new recipe has none.
    private var isDirty: Bool {
        startsDirty || formState != openedState
    }

    private var calculation: RecipeCalculation {
        RecipeStore.calculate(ingredients, servings: servings, cookedWeightGrams: cookedWeightGrams)
    }

    /// Why Save is disabled, if it is.
    private var saveCheck: RecipeSaveCheck {
        RecipeSaveCheck(
            nameIsBlank: name.trimmed.isEmpty,
            problems: calculation.problems,
            unmatchedLines: review.unmatched.count,
            linkIsInvalid: RecipeLink.parse(sourceLink) == .invalid,
            photoIsLoading: photosLoad != nil
        )
    }

    /// Whether the form differs from the saved recipe, so Share (which
    /// sends the saved recipe) is offered only when they match. A new recipe
    /// has nothing saved to share.
    private var hasUnsavedChanges: Bool {
        guard let recipe else { return true }
        let stored = recipe.sortedIngredients
        guard ingredients.count == stored.count else { return true }
        for (draft, row) in zip(ingredients, stored) {
            if draft.reference != nil || draft.liveFood?.persistentModelID != row.food?.persistentModelID || draft.amount != row.amount {
                return true
            }
        }
        func blankToNil(_ text: String?) -> String? {
            let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed?.isEmpty == false ? trimmed : nil
        }
        return name.trimmed != recipe.name
            || servings != recipe.recipeServings
            || cookedWeightGrams != recipe.recipeCookedWeightGrams
            || photo != recipe.thumbnailData
            || rating != RecipeRating.normalized(recipe.rating)
            || blankToNil(method) != blankToNil(recipe.recipeMethod)
            || (RecipeLink.normalized(sourceLink) ?? blankToNil(sourceLink)) != blankToNil(recipe.recipeSourceURL)
    }

    private func shareButton(for recipe: Food) -> some View {
        ShareRecipeButton(
            recipe: recipe,
            blockedReason: hasUnsavedChanges ? String(localized: "Save your changes before sharing.") : nil
        )
    }

    var body: some View {
        let saveCheck = saveCheck
        NavigationStack(path: $path) {
            Form {
                if let notice = review.notice {
                    RecipeImportNoticeSection(notice: notice)
                }
                detailsSection(saveCheck)
                if !review.unmatched.isEmpty {
                    UnmatchedIngredientsSection(items: review.unmatched) { item in
                        useSuggestion(for: item)
                    } choose: { id in
                        path.append(.chooseFood(id))
                    } remove: { id in
                        review.remove(id)
                    } removeAll: {
                        linesToRemove = review.unmatched.count
                        confirmingRemoveAll = true
                    }
                }
                ingredientsSection
                nutritionSection
                photoSection
                RecipeMethodSourceSections(method: $method, sourceLink: $sourceLink)
                #if os(macOS)
                // A Mac sheet shows only its Cancel and Save in the bottom
                // bar, so Share is a row of the form there.
                if let recipe, recipe.modelContext != nil, !recipe.isDeleted {
                    Section {
                        shareButton(for: recipe)
                    }
                }
                #endif
            }
            .formStyle(.grouped)
            .numberFieldForm()
            .photoPreview($photoPreview)
            // The form UI tests scroll, which on iPad isn't the first list on screen.
            .accessibilityIdentifier("recipe-form")
            #if os(macOS)
            // Photos dropped, pasted or imported from an iPhone become the
            // recipe's photo, as in Scan Food.
            .importsImages { images in setPhoto(images.first) }
            #endif
            .navigationTitle(recipe == nil ? String(localized: "New Recipe") : String(localized: "Edit Recipe"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton()
                }
                #if os(iOS)
                if let recipe, recipe.modelContext != nil, !recipe.isDeleted {
                    ToolbarItem(placement: .primaryAction) {
                        shareButton(for: recipe)
                    }
                }
                #endif
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!saveCheck.canSave)
                        .accessibilityHint(saveCheck.first.map { Text($0.message) } ?? Text(verbatim: ""))
                        .accessibilityIdentifier("recipe-save")
                }
            }
            .navigationDestination(for: RecipeRoute.self) { route in
                destination(route)
            }
            .alert(isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } }), error: saveError.map { RecipeSaveAlert(error: $0) }) { _ in
                Button("OK") { saveError = nil }
            } message: { alert in
                // The alert shows only the error's description by itself.
                Text(alert.recoverySuggestion ?? "")
            }
            .confirmationDialog(
                "Remove \(linesToRemove) lines that need a food?",
                isPresented: $confirmingRemoveAll,
                titleVisibility: .visible
            ) {
                Button("Remove Lines", role: .destructive) { review.unmatched.removeAll() }
                    .accessibilityIdentifier("confirm-remove-unmatched")
            } message: {
                Text("The recipe won’t include them or their nutrition.")
            }
            // One presenter of each kind, outside the form (issue #56): the
            // photo is added only once the camera has closed.
            #if os(iOS)
            .fullScreenCover(isPresented: $cameraShown, onDismiss: addCapturedPhoto) {
                camera
            }
            #else
            .sheet(isPresented: $cameraShown, onDismiss: addCapturedPhoto) {
                camera
            }
            #endif
            .photosPicker(isPresented: $photosPickerShown, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                let load = UUID()
                photosLoad = load
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    guard photosLoad == load else { return }
                    photosLoad = nil
                    setPhoto(data.flatMap(ImageImport.image(from:)))
                }
            }
            .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image]) { result in
                guard case .success(let url) = result else { return }
                setPhoto(ImageImport.image(contentsOf: url))
            }
            // Read in the body, so the section's buttons re-render the
            // presenters when they set them (issue #34).
            .observes(cameraShown)
            .observes(photosPickerShown)
            .observes(fileImporterShown)
        }
        .guardsUnsavedChanges(
            isDirty,
            title: recipe == nil ? String(localized: "Discard this new recipe?") : String(localized: "Discard your changes to this recipe?")
        )
        .task {
            if let recipe {
                containsLoop = RecipeStore.containsLoop(recipe, in: modelContext)
            }
            #if os(macOS)
            if !LabelScanService.isStubbed {
                canTakePhoto = MacCamera.hasCamera
            }
            #endif
        }
        .task {
            await startFromMeal()
        }
        #if os(macOS)
        // Short enough that the sheet's button bar stays above the Dock on
        // a small screen; the form scrolls.
        .frame(minWidth: 460, idealWidth: 520, minHeight: 420, idealHeight: 560)
        #endif
    }

    // MARK: Sections

    private var photoSection: some View {
        RecipePhotoSection(
            photo: photo,
            message: photoMessage,
            canTakePhoto: canTakePhoto,
            rating: $rating,
            choose: choosePhoto,
            remove: removePhoto,
            show: { photoPreview = PhotoPreviewRequest.food(name: name, front: photo, panel: nil) }
        )
    }

    /// The name, servings and cooked weight, with what they still need in
    /// the footer. A missing name is only mentioned once there is an
    /// ingredient, so a new recipe doesn't open on a warning.
    private func detailsSection(_ saveCheck: RecipeSaveCheck) -> some View {
        Section {
            TextField("Name", text: $name, selection: $nameSelection)
                .focused($nameFocused)
                .onChange(of: nameFocused) { _, focused in
                    // A field placing its caret as it takes focus replaces
                    // a selection set before, so select the meal's default
                    // name again once focus has arrived.
                    guard focused, let start, name == start.name else { return }
                    Task { @MainActor in
                        await Task.yield()
                        selectName()
                    }
                }
                .accessibilityIdentifier("recipe-name")
            LabeledContent("Servings") {
                NumberField(title: "Servings", value: $servings)
                    .accessibilityIdentifier("recipe-servings")
            }
            LabeledContent("Cooked Weight") {
                HStack {
                    NumberField(title: "Cooked Weight", value: $cookedWeightGrams)
                        .accessibilityIdentifier("recipe-cooked-weight")
                    Text(verbatim: "g").foregroundStyle(.secondary)
                }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if saveCheck.reasons.contains(.name), !ingredients.isEmpty {
                    needed(.name, identifier: "recipe-needs-name")
                }
                if saveCheck.reasons.contains(.servings) {
                    needed(.servings, identifier: "recipe-needs-servings")
                }
                if saveCheck.reasons.contains(.cookedWeight) {
                    needed(.cookedWeight, identifier: "recipe-needs-cooked-weight")
                }
                if !saveCheck.reasons.contains(.servings), !saveCheck.reasons.contains(.cookedWeight) {
                    Text("How many servings the recipe makes. Weigh the finished dish to log portions in grams as well.")
                }
            }
        }
    }

    private func needed(_ reason: RecipeSaveCheck.Reason, identifier: String) -> some View {
        Text(reason.message)
            .foregroundStyle(.red)
            .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var ingredientsSection: some View {
        Section {
            if containsLoop {
                Label {
                    Text("This recipe contains itself through another recipe, so it can’t be recalculated. Remove that recipe from this recipe’s ingredients.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                .accessibilityIdentifier("recipe-loop")
            }
            if ingredients.isEmpty && review.unmatched.isEmpty {
                ContentUnavailableView {
                    Label("No Ingredients", systemImage: "carrot")
                } description: {
                    Text("Add ingredients to see nutrition per serving.")
                        .accessibilityIdentifier("recipe-empty")
                } actions: {
                    Button("Add Ingredient") { path.append(.addIngredient) }
                        .accessibilityIdentifier("recipe-add-ingredient")
                }
            } else {
                ForEach(Array(ingredients.enumerated()), id: \.element.id) { index, draft in
                    ingredientRow(draft, index: index)
                }
                .onDelete { ingredients.remove(atOffsets: $0) }
                .onMove { ingredients.move(fromOffsets: $0, toOffset: $1) }
                Button("Add Ingredient", systemImage: "plus") { path.append(.addIngredient) }
                    .accessibilityIdentifier("recipe-add-ingredient")
            }
        } header: {
            Text("Ingredients")
        }
    }

    private func ingredientRow(_ draft: RecipeIngredientDraft, index: Int) -> some View {
        Button {
            path.append(.editAmount(draft.id))
        } label: {
            IngredientRow(
                draft: draft,
                unscalable: calculation.problems.contains(.unscalableIngredient(index: index)),
                energyUnit: energyUnit,
                importedLine: review.lines[draft.id]
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("recipe-ingredient-\(draft.label.name)")
        .accessibilityHint("Edits the amount")
        .contextMenu {
            Button("Edit Amount…", systemImage: "scalemass") { path.append(.editAmount(draft.id)) }
            Button("Move Up", systemImage: "arrow.up") { move(draft.id, by: -1) }
                .disabled(index == 0)
            Button("Move Down", systemImage: "arrow.down") { move(draft.id, by: 1) }
                .disabled(index == ingredients.count - 1)
            Divider()
            Button("Remove", systemImage: "trash", role: .destructive) { remove(draft.id) }
        }
        #if os(macOS)
        // Delete or Backspace removes the focused ingredient.
        .focusable()
        .onDeleteCommand { remove(draft.id) }
        #endif
    }

    @ViewBuilder
    private var nutritionSection: some View {
        let calculation = calculation
        Section {
            if ingredients.isEmpty {
                Text("Nutrition per serving appears here as you add ingredients.")
                    .foregroundStyle(.secondary)
            } else if calculation.problems.contains(.invalidServings) {
                Text("Nutrition per serving appears here once you enter the servings.")
                    .foregroundStyle(.secondary)
            } else {
                let perServing = calculation.perServing
                LabeledContent("Energy") {
                    Text(prefix(.energy, calculation) + (perServing[.energy].map { energyUnit.format(kilocalories: $0) } ?? String(localized: "Unknown")))
                        .accessibilityIdentifier("recipe-energy-per-serving")
                }
                ForEach(perServing.knownNutrients.filter { $0 != .energy }) { nutrient in
                    LabeledContent {
                        Text(prefix(nutrient, calculation) + nutrient.format(perServing[nutrient] ?? 0))
                    } label: {
                        Text(nutrient.name)
                            .padding(.leading, CGFloat(nutrient.labelIndent) * 12)
                    }
                }
            }
        } header: {
            Text("Nutrition per Serving")
        } footer: {
            if !calculation.incomplete.isEmpty, !ingredients.isEmpty {
                Text("≥ means some ingredients don’t list that nutrient, so the recipe has at least this much.")
            }
        }
    }

    private func prefix(_ nutrient: Nutrient, _ calculation: RecipeCalculation) -> String {
        calculation.incomplete.contains(nutrient) ? "≥ " : ""
    }

    // MARK: Navigation

    @ViewBuilder
    private func destination(_ route: RecipeRoute) -> some View {
        switch route {
        case .addIngredient:
            IngredientPicker(recipe: recipe, ingredients: ingredients) {
                path.removeAll()
            } onChoose: { food in
                path.append(.newAmount(food))
            } onChooseReference: { reference in
                path.append(.newReferenceAmount(reference))
            }
        case .newAmount(let food):
            AmountForm(
                title: food.name,
                brand: food.brand,
                basis: food.labelBasis,
                servings: food.servingSizes,
                labelNutrients: food.nutrients
            ) { amount in
                add(RecipeIngredientDraft(food: food, amount: amount))
            }
        case .newReferenceAmount(let reference):
            // Save copies the reference food, in the recipe's undoable edit.
            AmountForm(
                title: reference.name,
                basis: reference.labelBasis,
                servings: reference.portions,
                labelNutrients: reference.nutrients
            ) { amount in
                add(RecipeIngredientDraft(reference: reference, amount: amount))
            }
        case .chooseFood(let id):
            if let item = review.unmatched.first(where: { $0.id == id }) {
                IngredientPicker(recipe: recipe, ingredients: ingredients, initialSearch: item.searchQuery) { food in
                    path.append(.resolveAmount(id, food))
                } onChooseReference: { reference in
                    path.append(.resolveReferenceAmount(id, reference))
                }
            }
        case .resolveAmount(let id, let food):
            AmountForm(
                title: food.name,
                brand: food.brand,
                basis: food.labelBasis,
                servings: food.servingSizes,
                labelNutrients: food.nutrients,
                initial: importedAmount(id, basis: food.labelBasis, servings: food.servingSizes)
            ) { amount in
                review.resolve(id, with: RecipeIngredientDraft(food: food, amount: amount), in: &ingredients)
                path.removeAll()
            }
        case .resolveReferenceAmount(let id, let reference):
            AmountForm(
                title: reference.name,
                basis: reference.labelBasis,
                servings: reference.portions,
                labelNutrients: reference.nutrients,
                initial: importedAmount(id, basis: reference.labelBasis, servings: reference.portions)
            ) { amount in
                review.resolve(id, with: RecipeIngredientDraft(reference: reference, amount: amount), in: &ingredients)
                path.removeAll()
            }
        case .editAmount(let id):
            if let draft = ingredients.first(where: { $0.id == id }) {
                let label = draft.label
                AmountForm(
                    title: label.name,
                    basis: label.basis,
                    servings: label.servingSizes,
                    labelNutrients: label.nutrients,
                    initial: draft.amount
                ) { amount in
                    if let index = ingredients.firstIndex(where: { $0.id == id }) {
                        ingredients[index].amount = amount
                    }
                    path.removeAll()
                }
            }
        }
    }

    // MARK: Photo

    /// The system camera, or in stub mode (UI tests; the Simulator has no
    /// camera) a stand-in that returns a drawn dish.
    @ViewBuilder
    private var camera: some View {
        if LabelScanService.isStubbed {
            StubCamera(photo: SampleDishPhoto.make(), onFinish: finishCapture)
        } else {
            #if os(iOS)
            CameraPicker(onFinish: finishCapture)
                .ignoresSafeArea()
            #else
            MacCamera(onFinish: finishCapture)
            #endif
        }
    }

    /// Closes the camera, keeping its photo for `addCapturedPhoto`.
    private func finishCapture(_ image: CGImage?) {
        capturedPhoto = image
        cameraShown = false
    }

    /// Runs once the camera has finished closing.
    private func addCapturedPhoto() {
        guard let capturedPhoto else { return }
        self.capturedPhoto = nil
        setPhoto(capturedPhoto)
    }

    private func choosePhoto(_ source: RecipePhotoSource) {
        switch source {
        case .camera: cameraShown = true
        case .library: photosPickerShown = true
        case .file: fileImporterShown = true
        }
    }

    /// Keeps a chosen image as the stored thumbnail. `nil`, from a file or
    /// Photos item that couldn't be read, keeps the current photo and says
    /// why.
    private func setPhoto(_ image: CGImage?) {
        guard let image, let jpeg = LabelImage.thumbnailJPEG(from: image) else {
            photoMessage = String(localized: "This photo couldn’t be read. Choose another one.")
            return
        }
        photo = jpeg
        photoMessage = nil
        photosLoad = nil
    }

    private func removePhoto() {
        photo = nil
        photoMessage = nil
        photosLoad = nil
    }

    // MARK: Actions

    /// From a meal: selects the default name, so typing replaces it, then
    /// asks the on-device model for a dish name, which replaces the
    /// default only if the user hasn't changed it. Cancelled when the
    /// editor closes; a failure leaves the default without a message.
    private func startFromMeal() async {
        guard let start, recipe == nil, !nameSuggestionAsked else { return }
        nameSuggestionAsked = true
        nameFocused = true
        selectName()
        guard let suggestion = await start.suggestedName(), !Task.isCancelled,
              let replacement = RecipeNameSuggestion.replacement(for: suggestion, current: name, defaultName: start.name)
        else { return }
        name = replacement
        // Never takes focus back from another field: the user may be
        // typing there.
        if nameFocused { selectName() }
    }

    private func selectName() {
        nameSelection = TextSelection(range: name.startIndex..<name.endIndex)
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let index = ingredients.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard ingredients.indices.contains(target) else { return }
        ingredients.swapAt(index, target)
    }

    /// Adds an ingredient and goes back to the picker for the next one.
    private func add(_ draft: RecipeIngredientDraft) {
        ingredients.append(draft)
        path = [.addIngredient]
        AccessibilityNotification.Announcement(String(localized: "Added \(draft.label.name)")).post()
    }

    /// Resolves an imported line with its suggested food: at once when the
    /// line's amount fits it, else after the user enters one.
    private func useSuggestion(for item: UnmatchedIngredient) {
        switch item.usableSuggestion {
        case .food(let food, let amount):
            guard let food = modelContext.liveModel(of: food) else {
                path.append(.chooseFood(item.id))
                return
            }
            if let amount {
                review.resolve(item.id, with: RecipeIngredientDraft(food: food, amount: amount), in: &ingredients)
            } else {
                path.append(.resolveAmount(item.id, food))
            }
        case .reference(let reference, let amount):
            if let amount {
                review.resolve(item.id, with: RecipeIngredientDraft(reference: reference, amount: amount), in: &ingredients)
            } else {
                path.append(.resolveReferenceAmount(item.id, reference))
            }
        case nil:
            // Deleted since the row was drawn (another window, or iCloud),
            // as above.
            path.append(.chooseFood(item.id))
        }
    }

    private func remove(_ id: UUID) {
        ingredients.removeAll { $0.id == id }
    }

    /// An unmatched line's own amount, when it fits the food chosen for it.
    private func importedAmount(_ id: UUID, basis: LabelBasis, servings: [ServingSize]) -> EntryAmount? {
        guard let item = review.unmatched.first(where: { $0.id == id }) else { return nil }
        return IngredientMatcher.amount(for: item.parsed, basis: basis, servingSizes: servings)
    }

    private func save() {
        let undoManager = windowUndoManager ?? sheetUndoManager
        do {
            _ = try modelContext.edit(undoManager: undoManager) {
                try RecipeStore.save(
                    recipe,
                    name: name,
                    servings: servings,
                    cookedWeightGrams: cookedWeightGrams,
                    photo: photo,
                    rating: rating,
                    ingredients: ingredients,
                    method: method,
                    sourceURL: RecipeLink.normalized(sourceLink),
                    in: modelContext
                )
            }
            undoManager?.setActionName(recipe == nil ? String(localized: "New Recipe") : String(localized: "Edit Recipe"))
            dismiss()
        } catch let error as RecipeSaveError {
            saveError = error
        } catch {
            saveError = .invalid([])
        }
    }
}

/// Where the recipe editor's navigation goes.
enum RecipeRoute: Hashable {
    case addIngredient
    case newAmount(Food)
    case newReferenceAmount(ReferenceFood)
    case editAmount(UUID)
    /// The picker for an imported line that needs a food.
    case chooseFood(UUID)
    case resolveAmount(UUID, Food)
    case resolveReferenceAmount(UUID, ReferenceFood)
}

private extension RecipeSaveCheck.Reason {
    /// What to do about it: beside the field, and as Save's VoiceOver hint.
    var message: String {
        switch self {
        case .name: String(localized: "Give the recipe a name.")
        case .servings: String(localized: "Enter how many servings this recipe makes.")
        case .cookedWeight: String(localized: "Enter the finished dish’s weight in grams, or leave it empty.")
        case .noIngredients: String(localized: "Add an ingredient.")
        case .unmatchedLines: String(localized: "Choose a food for each line that needs one, or remove the line.")
        case .unconvertibleAmount: String(localized: "Choose another amount for the ingredient that can’t be converted.")
        case .invalidLink: String(localized: "Enter a web link, such as https://example.com/recipe.")
        case .photoLoading: String(localized: "The photo is still loading.")
        }
    }
}

/// Why Save didn't work, for the editor's alert. Save is disabled while the
/// recipe is invalid, so this mostly covers a loop made in another window.
private struct RecipeSaveAlert: LocalizedError {
    let error: RecipeSaveError

    var errorDescription: String? {
        error == .recipeDeleted ? DeletedItem.recipe.title : String(localized: "Couldn’t Save the Recipe")
    }

    var recoverySuggestion: String? {
        switch error {
        case .loop:
            String(localized: "An ingredient contains this recipe. Remove it and try again.")
        case .emptyName:
            String(localized: "Give the recipe a name.")
        case .invalid:
            String(localized: "Check the servings, cooked weight and ingredient amounts.")
        case .recipeDeleted:
            DeletedItem.message
        }
    }
}

/// An ingredient in the editor: its name (marked if its food was deleted),
/// the amount and that amount's energy, or why the amount doesn't work.
private struct IngredientRow: View {
    let draft: RecipeIngredientDraft
    let unscalable: Bool
    let energyUnit: EnergyUnit
    /// The imported line this ingredient was matched from, if any.
    var importedLine: String?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(draft.isDeleted ? .secondary : .primary)
                if unscalable {
                    Label {
                        Text("This amount can’t be converted for this food. Choose another amount.")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    .font(.subheadline)
                } else {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let importedLine {
                    Text("From “\(importedLine)”")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        draft.isDeleted ? String(localized: "\(draft.label.name) (deleted)") : draft.label.name
    }

    /// "2 cups · 400 g · 460 kcal".
    private var detail: String {
        let label = draft.label
        var parts = [draft.amount.displayText(basis: label.basis, sizes: label.servingSizes)]
        if let factor = try? ServingScaler.factor(for: draft.amount, basis: label.basis, servings: label.servingSizes),
           let energy = label.nutrients[.energy] {
            parts.append(energyUnit.format(kilocalories: energy * factor))
        }
        return parts.joined(separator: " · ")
    }
}

/// Chooses a food to add to a recipe: any food or recipe except this recipe
/// and the recipes that contain it.
///
/// While adding ingredients it stays open: the editor comes back here after
/// each amount, with the search cleared and the food marked, until Done.
struct IngredientPicker: View {
    let recipe: Food?
    /// The recipe's ingredients so far, which are marked in the list.
    let ingredients: [RecipeIngredientDraft]
    /// Closes the picker. `nil` while choosing the food for one imported
    /// line, which goes back to the editor by itself.
    let onDone: (() -> Void)?
    let onChoose: (Food) -> Void
    /// A reference food, copied when the recipe is saved.
    let onChooseReference: (ReferenceFood) -> Void

    /// - Parameter initialSearch: the search to start with, such as an
    ///   imported line's food words.
    init(
        recipe: Food?,
        ingredients: [RecipeIngredientDraft],
        initialSearch: String = "",
        onDone: (() -> Void)? = nil,
        onChoose: @escaping (Food) -> Void,
        onChooseReference: @escaping (ReferenceFood) -> Void
    ) {
        self.recipe = recipe
        self.ingredients = ingredients
        self.onDone = onDone
        self.onChoose = onChoose
        self.onChooseReference = onChooseReference
        _searchText = State(initialValue: initialSearch)
    }

    @Environment(\.modelContext) private var modelContext
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    // Refreshes the list when foods change, and finds reference copies.
    @Query(Food.byName) private var foods: [Food]
    @State private var searchText = ""
    #if os(iOS)
    /// Whether the search is active. An added ingredient ends it: an active
    /// search hides Done on iPhone.
    @State private var searchPresented = false
    #endif
    @State private var addingFood = false
    @State private var referenceResults = ReferenceResults()

    private var isSearching: Bool { !searchText.trimmed.isEmpty }

    var body: some View {
        let candidates = loadCandidates()
        let shown = (candidates ?? []).filter { $0.matches(searchText) }
        let references = candidates != nil && isSearching ? referenceResults.foods : []
        let added = Set(ingredients.compactMap { $0.liveFood?.persistentModelID })
        let addedReferences = Set(ingredients.compactMap { $0.reference?.id })
        List {
            ForEach(shown) { food in
                foodRow(food, isAdded: added.contains(food.persistentModelID))
            }
            ReferenceFoodsSection(results: references) { reference in
                Button {
                    onChooseReference(reference)
                } label: {
                    HStack {
                        ReferenceFoodRow(food: reference, energyUnit: energyUnit)
                        Spacer()
                        if addedReferences.contains(reference.id) { addedMark }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ingredient-reference-\(reference.id)")
            }
        }
        .overlay {
            if candidates == nil {
                ContentUnavailableView {
                    Label("Can’t Add Ingredients", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("This recipe contains itself through another recipe. Remove that recipe from this recipe’s ingredients first.")
                }
            } else if foods.isEmpty && !isSearching {
                ContentUnavailableView {
                    Label("No Foods", systemImage: AppSection.foods.systemImage)
                } description: {
                    Text("Recipes are made from your foods. Add one from its nutrition label, or search for Reference Foods, such as flour.")
                } actions: {
                    Button("New Food") { addingFood = true }
                        .accessibilityIdentifier("ingredient-new-food")
                }
            } else if shown.isEmpty && references.isEmpty && isSearching && referenceResults.isCurrent(for: searchText) {
                ContentUnavailableView.search(text: searchText)
            }
        }
        // Searches the reference foods off the main thread, again whenever
        // the text or the user's copies change.
        .task(id: ReferenceQuery(text: searchText, copied: ReferenceSearch.copiedIDs(foods))) {
            let results = await ReferenceSearch.results(for: searchText, excluding: ReferenceSearch.copiedIDs(foods))
            if !Task.isCancelled { referenceResults = results }
        }
        #if os(iOS)
        .searchable(text: $searchText, isPresented: $searchPresented, prompt: "Search Foods")
        #else
        .searchable(text: $searchText, prompt: "Search Foods")
        #endif
        .onChange(of: ingredients.count) {
            searchText = ""
            #if os(iOS)
            searchPresented = false
            #endif
        }
        .navigationTitle("Add Ingredient")
        .toolbar {
            if let onDone {
                #if os(macOS)
                // A Mac sheet draws a confirmation action as its default
                // button, which would take Return from the search field. Here
                // Done is a plain button that also closes with Escape, as in
                // Add Food.
                ToolbarItem(placement: .cancellationAction) { doneButton(onDone) }
                #else
                ToolbarItem(placement: .confirmationAction) { doneButton(onDone) }
                #endif
            }
        }
        .sheet(isPresented: $addingFood) {
            NewFoodSheet()
        }
    }

    private func doneButton(_ onDone: @escaping () -> Void) -> some View {
        Button("Done", action: onDone)
            .accessibilityIdentifier("ingredient-picker-done")
    }

    /// Marks a food that is already in the recipe. It can be added again.
    private var addedMark: some View {
        Image(systemName: "checkmark")
            .foregroundStyle(.tint)
            .accessibilityLabel("Added")
    }

    private func foodRow(_ food: Food, isAdded: Bool) -> some View {
        Button {
            onChoose(food)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name)
                    // "Oikos · 130 kcal per ¾ cup (175 g)", as in Foods.
                    Text([food.brand, food.energySummary(in: energyUnit)].compactMap(\.self).joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isAdded { addedMark }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ingredient-food-\(food.name)")
    }

    /// `nil` when the recipe already contains itself.
    private func loadCandidates() -> [Food]? {
        _ = foods.count
        return try? RecipeStore.candidates(for: recipe, in: modelContext)
    }
}

/// What the recipe editor holds, compared with what it opened with to tell
/// whether Cancel would lose anything.
private struct RecipeFormState: Equatable {
    struct Ingredient: Equatable {
        let id: UUID
        let food: PersistentIdentifier?
        let reference: String?
        let amount: EntryAmount
    }

    let name: String
    let servings: Double?
    let cookedWeightGrams: Double?
    let ingredients: [Ingredient]
    let method: String
    let sourceLink: String
    let photo: Data?
    let rating: Int?
    /// The ingredients themselves, to fill the editor with; compared
    /// through `ingredients`.
    let drafts: [RecipeIngredientDraft]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.servings == rhs.servings
            && lhs.cookedWeightGrams == rhs.cookedWeightGrams && lhs.ingredients == rhs.ingredients
            && lhs.method == rhs.method && lhs.sourceLink == rhs.sourceLink
            && lhs.photo == rhs.photo && lhs.rating == rhs.rating
    }

    @MainActor
    init(
        name: String,
        servings: Double?,
        cookedWeightGrams: Double?,
        ingredients: [RecipeIngredientDraft],
        method: String,
        sourceLink: String,
        photo: Data?,
        rating: Int?
    ) {
        self.name = name
        self.servings = servings
        self.cookedWeightGrams = cookedWeightGrams
        self.ingredients = ingredients.map {
            Ingredient(id: $0.id, food: $0.food?.persistentModelID, reference: $0.reference?.id, amount: $0.amount)
        }
        self.method = method
        self.sourceLink = sourceLink
        self.photo = photo
        self.rating = rating
        drafts = ingredients
    }
}
