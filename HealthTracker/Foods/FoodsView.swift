import HealthCore
import HealthStore
import LabelScanning
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The food library: search, add, edit, merge and delete foods and
/// recipes.
struct FoodsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(Food.byName) private var foods: [Food]
    @Query(PendingScan.newestFirst) private var pendingScans: [PendingScan]
    @Query private var menus: [RestaurantMenu]
    @Binding var newItem: NewItem?
    /// A name Siri asked to open New Food with.
    @Binding var newFoodName: String?
    /// A recipe file opened from outside the app, for the import review.
    @Binding var openedRecipe: URL?
    /// A PDF opened from outside the app, for the restaurant menu import.
    @Binding var openedMenu: URL?
    /// The window's Show/Hide Inspector choice.
    @Binding var inspectorShown: Bool
    @Environment(\.inspectorAvailable) private var usesInspector
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    @State private var recipeFileImporterShown = false
    /// Why the last recipe file couldn't be imported.
    @State private var recipeFileFailure: RecipeImportFailure?
    /// Choose Another File… was pressed in the recipe file alert: the file
    /// panel opens once the alert has closed.
    @State private var choosingAnotherRecipeFile = false
    @State private var searchText = ""
    /// Whether the search field is open (iOS), so a queued scan can close it.
    @State private var searchPresented = false
    /// A just-queued scan to scroll to, once the list has its row.
    @State private var revealedScan: PersistentIdentifier?
    @State private var selection = Set<FoodListItem>()
    @State private var sheet: FoodSheet?
    /// The photos being shown full size in Quick Look.
    @State private var photoPreview: PhotoPreviewRequest?
    @State private var referenceResults = ReferenceResults()
    @State private var restaurantResults = RestaurantResults()
    /// The Restaurants list is pushed over the foods.
    @State private var showsRestaurants = false
    /// The restaurant whose menu is shown over that list.
    @State private var openRestaurant: PersistentIdentifier?
    /// A sheet or question is up on the Restaurants screens.
    @State private var restaurantsBusy = false
    /// The Undo banner after a delete, dismiss or merge (iOS).
    @State private var undoOffer: UndoOffer?
    /// Foods (and scans) waiting for the in-use confirmation.
    @State private var pendingDeletion: PendingFoodDeletion?
    @SceneStorage("foodsFavoritesOnly") private var favoritesOnly = false
    #if os(iOS)
    /// Edit mode gives the list multiple selection on iPhone and iPad.
    @State private var editMode = EditMode.inactive
    #endif

    private var filteredFoods: [Food] {
        foods.filter { (!favoritesOnly || $0.isFavorite) && $0.matches(searchText) }
    }

    #if os(macOS)
    /// The one selected recipe, when it can be shared (File > Share Recipe…).
    private var shareableRecipe: ShareableRecipe? {
        guard selection.count == 1, let recipe = selectedFoods.first, recipe.isRecipe,
              RecipeShareExporter.problem(for: recipe) == nil else { return nil }
        return ShareableRecipe(recipe, in: modelContext)
    }
    #endif

    /// Where the search field sits. On iPhone it is always shown under the
    /// title: in the default placement, Foods shown first at launch (the
    /// window restored to it) started with the field collapsed under the
    /// navigation bar, and it stayed hidden after switching tabs until the
    /// list was pulled down. iPad keeps its toolbar search.
    private var searchPlacement: SearchFieldPlacement {
        #if os(iOS)
        horizontalSizeClass == .compact ? .navigationBarDrawer(displayMode: .always) : .automatic
        #else
        .automatic
        #endif
    }

    private var selectedFoods: [Food] { foods.filter { selection.contains(.food($0.persistentModelID)) } }

    /// Reference foods matching the search. The favourites filter hides
    /// them: a reference food becomes a favourite only as a copy.
    private var referenceFoods: [ReferenceFood] {
        favoritesOnly || !isSearching ? [] : referenceResults.foods
    }

    private var selectedReferences: [ReferenceFood] {
        referenceFoods.filter { selection.contains(.reference($0.id)) }
    }

    private var isSearching: Bool { !searchText.trimmed.isEmpty }

    /// Restaurant foods matching the search, hidden by the favourites
    /// filter as reference foods are.
    private var restaurantFoods: [RestaurantMenuSearch.Result] {
        favoritesOnly || !isSearching ? [] : restaurantResults.foods
    }

    private var selectedRestaurantFoods: [RestaurantMenuSearch.Result] {
        restaurantFoods.filter { selection.contains(.restaurant($0.id)) }
    }

    /// The Restaurants row, hidden like To Review while searching or showing
    /// favourites.
    private var showsRestaurantsRow: Bool {
        !menus.allSatisfy(\.isDeleted) && !favoritesOnly && !isSearching
    }

    /// To Review hides while searching or showing favourites.
    private var shownScans: [PendingScan] {
        favoritesOnly || isSearching ? [] : pendingScans
    }

    private var selectedScans: [PendingScan] {
        pendingScans.filter { selection.contains(.pendingScan($0.persistentModelID)) }
    }

    /// Selected scans that can be read again here, for Food > Rescan.
    private var rescannable: [PendingScan] {
        let scans = selectedScans
        return !scans.isEmpty && scans.allSatisfy({ PendingScanStatus($0).canRescan }) ? scans : []
    }

    /// The first scan ready for the user, for Food > Review Scan.
    private var firstReviewableScan: PendingScan? {
        pendingScans.reversed().first { scan in
            let status = PendingScanStatus(scan)
            return status.canReview && !status.isWorking
        }
    }

    /// Shows only favourites, or all foods again.
    private var favoritesFilter: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Toggle(isOn: $favoritesOnly) {
                Label("Favourites", systemImage: favoritesOnly ? "star.fill" : "star")
            }
            .toggleStyle(.button)
            .help(favoritesOnly ? "Show All Foods" : "Show Only Favourites")
            .accessibilityIdentifier("foods-favorites-filter")
        }
    }

    private var foodList: some View {
        ScrollViewReader { proxy in
            list
                .onChange(of: shownScans.map(\.persistentModelID)) { scrollToRevealedScan(with: proxy) }
                .onChange(of: revealedScan) { scrollToRevealedScan(with: proxy) }
        }
        .undoBanner($undoOffer, undoManager: undoManager)
        // On the list, not a row: a dialog presented from a row breaks the
        // Mac's undo (#256).
        .confirmationDialog(
            pendingDeletion?.title ?? "",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { deletion in
            Button(deletion.buttonTitle, role: .destructive) {
                delete(deletion.foods, scans: deletion.scans)
            }
            .accessibilityIdentifier("confirm-delete-food")
        } message: { deletion in
            Text(deletion.message)
        }
    }

    /// Scrolls to the queued scan once the list shows it, then forgets it.
    private func scrollToRevealedScan(with proxy: ScrollViewProxy) {
        guard let id = revealedScan, shownScans.contains(where: { $0.persistentModelID == id }) else { return }
        revealedScan = nil
        // On the next turn of the run loop: when a search or filter has just
        // cleared, To Review is added in this same update and its row isn't
        // laid out yet, so scrolling now could do nothing.
        Task { @MainActor in
            withAnimation { proxy.scrollTo(FoodListItem.pendingScan(id), anchor: .top) }
        }
    }

    /// Shows a scan the Scan Food sheet just queued: To Review hides while
    /// searching or showing favourites, so those filters clear. The
    /// selection is left alone.
    private func reveal(_ id: PersistentIdentifier) {
        if isSearching || favoritesOnly {
            searchText = ""
            searchPresented = false
            favoritesOnly = false
        }
        revealedScan = id
    }

    /// The list's rows, top to bottom.
    private var shownRows: [FoodListItem] {
        (showsRestaurantsRow ? [.restaurants] : [])
            + shownScans.map { .pendingScan($0.persistentModelID) }
            + filteredFoods.map { .food($0.persistentModelID) }
            + restaurantFoods.map { .restaurant($0.id) }
            + referenceFoods.map { .reference($0.id) }
    }

    private var list: some View {
        List(selection: $selection) {
            if showsRestaurantsRow {
                restaurantsRow
            }
            PendingScansSection(scans: shownScans) { scans in
                undoOffer = PendingScanActions.dismiss(scans, in: modelContext, undoManager: undoManager)
            } row: { scan in
                PendingScanRow(scan: scan)
                    .id(FoodListItem.pendingScan(scan.persistentModelID))
                    .tag(FoodListItem.pendingScan(scan.persistentModelID))
            }
            ForEach(filteredFoods) { food in
                FoodRow(food: food, energyUnit: energyUnit)
                    .tag(FoodListItem.food(food.persistentModelID))
                    .swipeActions(edge: .leading) {
                        Button(Favorites.title(for: [food]), systemImage: Favorites.systemImage(for: [food])) {
                            Favorites.toggle([food], in: modelContext, undoManager: undoManager)
                        }
                        .tint(.yellow)
                    }
            }
            .onDelete { offsets in
                requestDelete(offsets.map { filteredFoods[$0] })
            }
            RestaurantFoodsSection(results: restaurantFoods) { result in
                RestaurantFoodRow(result: result, energyUnit: energyUnit)
                    .accessibilityIdentifier("restaurant-row-\(result.rowIdentifier)")
                    .tag(FoodListItem.restaurant(result.id))
            }
            ReferenceFoodsSection(results: referenceFoods) { reference in
                ReferenceFoodRow(food: reference, energyUnit: energyUnit)
                    .accessibilityIdentifier("reference-row-\(reference.id)")
                    .tag(FoodListItem.reference(reference.id))
                    .swipeActions(edge: .leading) {
                        Button("Add to Favourites", systemImage: "star") {
                            ReferenceFoodActions.favorite([reference], in: modelContext, undoManager: undoManager)
                        }
                        .tint(.yellow)
                    }
            }
        }
        .measuresInsertedRows(shownRows)
        // One modifier whether or not there's a primary action, so the list
        // keeps its identity (and scroll position) when edit mode or the
        // inspector's availability changes it.
        .contextMenu(forSelectionType: FoodListItem.self, menu: menu, primaryAction: listPrimaryAction)
        // Searches the reference foods off the main thread, again whenever
        // the text or the user's copies change.
        .task(id: ReferenceQuery(text: searchText, copied: ReferenceSearch.copiedIDs(foods))) {
            let results = await ReferenceSearch.results(for: searchText, excluding: ReferenceSearch.copiedIDs(foods))
            if !Task.isCancelled { referenceResults = results }
        }
        .restaurantFoodSearch(searchText, copiesIn: foods, results: $restaurantResults)
        .photoPreview($photoPreview)
        #if os(macOS)
        // Space previews the selected item's photos, as in Finder. Quick
        // Look's own panel closes itself on Space.
        .onKeyPress(.space) {
            guard sheet == nil, let request = selectedPhotoRequest else { return .ignored }
            photoPreview = request
            return .handled
        }
        .onDeleteCommand {
            // One undo step for scans and foods together.
            requestDelete(selection.compactMap(food(for:)), scans: selection.compactMap(scan(for:)))
        }
        // Photos dropped, pasted or imported from an iPhone open Scan Food
        // with them; a dropped PDF opens the restaurant menu import.
        .importsImages(onDroppedPDF: { sheet = .importMenu(reading: $0) }) { images in
            if !images.isEmpty { sheet = .scan(images: images) }
        }
        #endif
        .searchable(text: $searchText, isPresented: $searchPresented, placement: searchPlacement, prompt: FoodSearchScope.prompt)
        .overlay {
            if foods.isEmpty && pendingScans.isEmpty && !isSearching {
                ContentUnavailableView {
                    Label("No Foods", systemImage: AppSection.foods.systemImage)
                } description: {
                    Text("Add a food from its nutrition label, then build recipes from your foods. Searching also finds Reference Foods, such as apples or flour.")
                }
                // It has no buttons, and mustn't cover the Restaurants row.
                .allowsHitTesting(false)
            } else if isSearching {
                // Wait for the reference search before saying nothing matched.
                if filteredFoods.isEmpty && restaurantFoods.isEmpty && referenceFoods.isEmpty
                    && (favoritesOnly || referenceResults.isCurrent(for: searchText)
                        && restaurantResults.isCurrent(for: searchText)) {
                    ContentUnavailableView.search(text: searchText)
                }
            } else if favoritesOnly && filteredFoods.isEmpty {
                ContentUnavailableView {
                    Label("No Favourites", systemImage: "star")
                } description: {
                    Text("Star a food to keep it here and at the top of Add Food.")
                }
                .accessibilityIdentifier("foods-no-favorites")
            }
        }
        .navigationTitle(AppSection.foods.title)
        .toolbar {
            // The favourites filter is its own group, apart from the add
            // buttons, which share its placement. On the Mac it comes after
            // them. On iPhone and iPad it comes first: when the toolbar has
            // no room, iOS moves the last items into More, so Import Recipe
            // and New Recipe go there first and the filter stays visible.
            #if os(iOS)
            favoritesFilter
            ToolbarSpacer(.fixed, placement: .primaryAction)
            #endif
            ToolbarItem(placement: .primaryAction) {
                Button("New Food", systemImage: "plus") { sheet = .new(FoodDraft()) }
                    .accessibilityIdentifier("add-food")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Scan Food", systemImage: "barcode.viewfinder") { sheet = .scan(images: []) }
                    .screenTip(FoodsTip.init)
                    .accessibilityIdentifier("scan-food")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("New Recipe", systemImage: "frying.pan") { sheet = .newRecipe }
                    .help("New Recipe")
                    .accessibilityIdentifier("add-recipe")
            }
            ToolbarItem(placement: .primaryAction) {
                // A plain menu rather than one with a primary action: when the
                // toolbar overflows (iPhone), a primary action is lost in the
                // More menu's submenu.
                Menu("Import", systemImage: "square.and.arrow.down") {
                    Button("Import Recipe…", systemImage: "link") { sheet = .importRecipe }
                        .accessibilityIdentifier("import-recipe-link-or-photos")
                    Button("Import Recipe File…", systemImage: "doc.zipper") { chooseRecipeFile() }
                        .accessibilityIdentifier("import-recipe-file")
                    Divider()
                    Button("Import Restaurant Menu…", systemImage: "menucard") { sheet = .importMenu() }
                        .accessibilityIdentifier("import-restaurant-menu")
                }
                .help("Import a Recipe or a Restaurant’s Menu")
                .accessibilityIdentifier("import-recipe")
            }
            #if os(macOS)
            ToolbarSpacer(.fixed, placement: .primaryAction)
            favoritesFilter
            #else
            ToolbarItem(placement: .topBarLeading) {
                EditButton()
                    .accessibilityIdentifier("foods-edit")
            }
            ToolbarItem(placement: .bottomBar) {
                if editMode.isEditing {
                    Button(mergeBarTitle, systemImage: "arrow.triangle.merge") { merge(selectedFoods) }
                        .labelStyle(.titleAndIcon)
                        .disabled(selectedFoods.count < 2)
                        .accessibilityIdentifier("merge-foods-bar")
                }
            }
            #endif
        }
        #if os(iOS)
        .environment(\.editMode, $editMode)
        // The bottom bar replaces the tab bar while editing, as in Photos.
        .toolbar(editMode.isEditing ? .hidden : .automatic, for: .tabBar)
        #endif
        // Applied before the sheet: a sheet inside the inspector may not
        // present on macOS.
        .sectionInspector(isPresented: $inspectorShown) { inspector }
        // One sheet per screen: separate sheet modifiers on one view, or on a
        // view and its ancestor, don't reliably present on macOS.
        .sheet(item: $sheet) { sheet in
            Group {
                switch sheet {
                case .new(let draft):
                    NewFoodSheet(draft: draft, showExisting: { food in
                        self.sheet = nil
                        select(food)
                    })
                case .editFood(let food), .editRecipe(let food):
                    EditFoodSheet(food: food, undoManager: undoManager)
                case .newRecipe:
                    RecipeEditor(recipe: nil, undoManager: undoManager)
                case .importRecipe:
                    RecipeImportSheet(undoManager: undoManager)
                case .reviewSharedRecipe(let shared):
                    RecipeImportReviewSheet(shared: shared, undoManager: undoManager) { recipe in
                        self.sheet = nil
                        select(recipe)
                    }
                case .scan(let images):
                    // Scan Food. Photos are read in the background: the sheet
                    // queues a scan and closes, and the list shows it in To
                    // Review.
                    ScanFoodSheet(
                        reads: .inBackground,
                        initialImages: images,
                        undoManager: undoManager,
                        onChoose: { food in
                            self.sheet = nil
                            select(food)
                        },
                        // The user's own food a barcode found. Plan 75's
                        // read-only detail will open here on compact width;
                        // until then it is selected, as `onChoose` does.
                        onFindExisting: { food in
                            self.sheet = nil
                            select(food)
                        },
                        onQueue: { id in
                            // Close the sheet here too, as the other scan
                            // sheets do: on macOS its own dismiss can leave it
                            // open once the list changes.
                            self.sheet = nil
                            reveal(id)
                        }
                    )
                case .reviewScan(let scan):
                    PendingScanReview(scan: scan, undoManager: undoManager) { food in
                        self.sheet = nil
                        select(food)
                    } onApplyLabel: { food, offer in
                        self.sheet = nil
                        select(food)
                        undoOffer = offer
                    } onDismissScan: { offer in
                        self.sheet = nil
                        undoOffer = offer
                    }
                case .merge(let foods):
                    MergeFoodsSheet(foods: foods) { plan in
                        let keptName = plan.kept.name
                        let count = plan.merged.count + 1
                        modelContext.edit(undoManager: undoManager) {
                            Food.merge(plan, in: modelContext)
                        }
                        undoOffer = UndoOffer.after(
                            actionName: String(localized: "Merge Foods"),
                            message: String(localized: "Merged \(count) Foods into \(keptName)"),
                            undoManager: undoManager,
                            systemImage: "arrow.triangle.merge"
                        )
                        select(plan.kept)
                    }
                case .reference(let reference):
                    ReferenceFoodDetail(food: reference) {
                        // Opens the new copy in its editor.
                        if let copy = addToMyFoods([reference]).first {
                            self.sheet = .editFood(copy)
                        }
                    }
                case .importMenu(let request, let restaurant):
                    RestaurantImportSheet(reading: request, into: restaurant, undoManager: undoManager) { _, offer in
                        self.sheet = nil
                        undoOffer = offer
                    }
                    // An opened file's iOS Inbox copy is let go.
                    .onDisappear {
                        if case .file(let url) = request { OpenedFiles.release(url) }
                    }
                case .restaurantFood(let food):
                    RestaurantFoodSheet(food: food) { use in
                        finish(food, use)
                    } onGone: {
                        restaurantResults.removeMenu(food.result.menuIdentifier)
                        self.sheet = nil
                    }
                }
            }
            // A tapped reminder waits for this sheet to close.
            .countsAsOpenForm()
            .uiTestColorScheme()
        }
        // A selection made where the inspector was available would otherwise
        // stay behind the compact list.
        .onChange(of: usesInspector) { _, available in
            if !available { selection.removeAll() }
        }
        #if os(iOS)
        // A tap selects where the list has no primary action, so a tapped
        // scan opens its review from the selection.
        .onChange(of: selection) { _, items in
            guard usesInspector, !editMode.isEditing, items.count == 1, let item = items.first else { return }
            if let scan = scan(for: item) {
                review(scan)
                selection.removeAll()
            } else if !inspectorShown, let result = restaurant(for: item) {
                // With the inspector open, it shows the food instead.
                selection.removeAll()
                choose(result)
            }
        }
        #endif
        // A merge or deletion, in this window or another, removes foods:
        // drop them from the selection, and close a sheet that shows one.
        .onChange(of: foods.map(\.persistentModelID)) { _, ids in
            let live = Set(ids)
            selection = selection.filter { item in
                guard case .food(let id) = item else { return true }
                return live.contains(id)
            }
            if let sheet, !sheet.foods.allSatisfy({ !$0.isDeleted && live.contains($0.persistentModelID) }) {
                self.sheet = nil
            }
        }
        // The same for scans dismissed or reviewed in another window. A scan
        // that comes back (undo, redo, a restore) is run again if it's this
        // device's.
        .onChange(of: pendingScans.map(\.persistentModelID)) { _, ids in
            PendingScanRunner.shared?.runWaitingScans()
            let live = Set(ids)
            selection = selection.filter { item in
                guard case .pendingScan(let id) = item else { return true }
                return live.contains(id)
            }
            if case .reviewScan(let scan) = sheet, scan.isDeleted || !live.contains(scan.persistentModelID) {
                self.sheet = nil
            }
        }
        .focusedSceneValue(\.reviewScan, sheet == nil && !showsRestaurants ? firstReviewableScan.map { scan in ReviewScanAction { review(scan) } } : nil)
        .focusedSceneValue(\.rescanScans, rescannable.isEmpty ? nil : RescanScansAction {
            for scan in rescannable { PendingScanActions.rescan(scan, in: modelContext, undoManager: undoManager) }
        })
        .focusedSceneValue(\.mergeFoods, selectedFoods.count >= 2 && sheet == nil ? MergeFoodsAction { merge(selectedFoods) } : nil)
        #if os(macOS)
        .focusedSceneValue(\.shareableRecipe, shareableRecipe)
        #endif
        .focusedSceneValue(\.quickLookPhoto, quickLookPhotoAction)
        .focusedFavoriteTarget(selectedFoods, context: modelContext, undoManager: undoManager)
        .focusedSceneValue(\.referenceTarget, addTarget)
        .onNewItem(.food, request: $newItem) { sheet = .new(FoodDraft()) }
        .onNewItem(.recipe, request: $newItem) { sheet = .newRecipe }
        .onNewItem(.importRecipe, request: $newItem) { sheet = .importRecipe }
        .onNewItem(.importRecipeFile, request: $newItem) { chooseRecipeFile() }
        .onNewItem(.importMenu, request: $newItem) { sheet = .importMenu() }
        .onNewItem(.scanFood, request: $newItem) { sheet = .scan(images: []) }
        // Siri found no food with a name and the user chose to add it: only
        // the name is filled in, nothing is estimated.
        .task(id: newFoodName) {
            guard let name = newFoodName else { return }
            newFoodName = nil
            var draft = FoodDraft()
            draft.name = name
            sheet = .new(draft)
        }
        // The toolbar buttons (New Food, Scan Food, New
        // Recipe, Import, Merge) set
        // `sheet`, and Import Recipe File… sets `recipeFileImporterShown`;
        // see `observes(_:)`.
        .observes(sheet == nil)
    }

    var body: some View {
        foodList
        .navigationDestination(isPresented: $showsRestaurants) {
            RestaurantsView(restaurant: $openRestaurant, requests: restaurantRequests)
        }
        // View > Show Restaurants. Not `onNewItem`, so it opens the list
        // whatever else is waiting.
        .onChange(of: newItem, initial: true) { showRestaurantsIfAsked() }
        // A shared recipe file: opened from outside the app, or picked. It
        // waits while another sheet or message is up, then shows its review.
        .fileImporter(isPresented: $recipeFileImporterShown, allowedContentTypes: [.healthTrackerRecipe]) { result in
            if case .success(let url) = result { openRecipeFile(url) }
        }
        .alert(
            "Can’t Import Recipe",
            isPresented: Binding(get: { recipeFileFailure != nil }, set: { if !$0 { closeRecipeFileFailure() } }),
            presenting: recipeFileFailure
        ) { failure in
            if failure.offersAnotherFile {
                Button("Choose Another File…") { choosingAnotherRecipeFile = true }
                    .accessibilityIdentifier("import-recipe-file-choose-file")
                Button("Cancel", role: .cancel) {}
                    .accessibilityIdentifier("import-recipe-file-error-cancel")
            } else {
                Button("OK") {}
                    .accessibilityIdentifier("import-recipe-file-error-ok")
            }
        } message: { failure in
            Text(failure.message)
        }
        .onAppear(perform: receiveOpenedRecipe)
        .onChange(of: openedRecipe) { receiveOpenedRecipe() }
        .onChange(of: sheet == nil) { receiveOpenedRecipe() }
        .onAppear(perform: receiveOpenedMenu)
        .onChange(of: openedMenu) { receiveOpenedMenu() }
        .onChange(of: sheet == nil) { receiveOpenedMenu() }
        .onChange(of: restaurantsBusy) { receiveOpenedMenu() }
        .onChange(of: recipeFileFailure == nil) {
            chooseAnotherRecipeFileIfAsked()
            receiveOpenedRecipe()
            receiveOpenedMenu()
        }
        // The alert's button and its closing can arrive in either order.
        .onChange(of: choosingAnotherRecipeFile) { chooseAnotherRecipeFileIfAsked() }
        .observes(recipeFileImporterShown)
        .observes(recipeFileFailure?.id)
    }

    // MARK: Restaurants

    private var restaurantsRow: some View {
        let count = menus.count { !$0.isDeleted }
        return Button(action: showRestaurants) {
            HStack {
                Label("Restaurants", systemImage: "menucard")
                Spacer()
                Text(count.formatted())
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.forward")
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .selectionDisabled()
        #if os(iOS)
        .disabled(editMode.isEditing)
        #endif
        .accessibilityIdentifier("foods-restaurants")
    }

    private func showRestaurants() {
        // Nothing stays selected for menu commands to act on behind the list.
        selection.removeAll()
        openRestaurant = nil
        showsRestaurants = true
    }

    private func showRestaurantsIfAsked() {
        // Once the list is up, its screens answer. This one, under them, can
        // still see the change, and mustn't take the request from them.
        guard newItem == .restaurants, !showsRestaurants else { return }
        newItem = nil
        showRestaurants()
    }

    private var restaurantRequests: RestaurantRequests {
        RestaurantRequests(
            newItem: $newItem, openedRecipe: $openedRecipe, openedMenu: $openedMenu, newFoodName: $newFoodName,
            isBusy: $restaurantsBusy,
            leave: {
                openRestaurant = nil
                showsRestaurants = false
            })
    }

    // MARK: Shared recipe files

    /// Opens the file panel for a recipe file. Under UI testing, takes the
    /// newest one from the test folder instead (the panel can't be driven).
    private func chooseRecipeFile() {
        if let folder = BackupFiles.uiTestFolder {
            if let url = BackupFiles.newestFile(in: folder, pathExtension: "htrecipe") { openRecipeFile(url) }
        } else {
            recipeFileImporterShown = true
        }
    }

    /// After Choose Another File…, opens the file panel once the alert has
    /// closed. A file opened from outside meanwhile comes first.
    private func chooseAnotherRecipeFileIfAsked() {
        guard choosingAnotherRecipeFile, recipeFileFailure == nil else { return }
        choosingAnotherRecipeFile = false
        if openedRecipe == nil, sheet == nil { chooseRecipeFile() }
    }

    /// Shows the file waiting in `openedRecipe` once nothing else is up.
    private func receiveOpenedRecipe() {
        guard let url = openedRecipe, sheet == nil, recipeFileFailure == nil else { return }
        // The opened file comes instead of Choose Another File…'s panel,
        // whichever of the button and the alert closing arrived first.
        choosingAnotherRecipeFile = false
        openedRecipe = nil
        openRecipeFile(url)
    }

    /// Shows the import for the PDF waiting in `openedMenu` once nothing
    /// else is up, here or on the Restaurants screens; a recipe file waiting
    /// too goes first.
    private func receiveOpenedMenu() {
        guard let url = openedMenu, openedRecipe == nil, sheet == nil, !restaurantsBusy, recipeFileFailure == nil else { return }
        openedMenu = nil
        OpenedFiles.retain(url)
        sheet = .importMenu(reading: .file(url))
    }

    /// Reads the file and shows its review, or the message for why it can't
    /// be imported. The file is held until either closes, then released
    /// (an iOS Inbox copy is deleted).
    private func openRecipeFile(_ url: URL) {
        // A message still up for an earlier file is replaced; let that file go.
        if let earlier = recipeFileFailure?.url, earlier != url {
            recipeFileFailure = nil
            OpenedFiles.release(earlier)
        }
        OpenedFiles.retain(url)
        switch RecipeImportFile.load(url, in: modelContext) {
        case .success(let shared):
            sheet = .reviewSharedRecipe(shared)
        case .failure(let failure):
            recipeFileFailure = failure
        }
    }

    private func closeRecipeFileFailure() {
        guard let failure = recipeFileFailure else { return }
        recipeFileFailure = nil
        OpenedFiles.release(failure.url)
    }

    /// The context menu for the clicked or selected rows.
    @ViewBuilder
    private func menu(_ items: Set<FoodListItem>) -> some View {
        let chosen = items.compactMap(food(for:))
        let references = items.compactMap(reference(for:))
        let scans = items.compactMap(scan(for:))
        if !scans.isEmpty {
            Button("Review…") { review(scans.first) }
                .disabled(scans.count != 1 || !PendingScanStatus(scans[0]).canReview)
            Button("Rescan", systemImage: "arrow.clockwise") {
                for scan in scans { PendingScanActions.rescan(scan, in: modelContext, undoManager: undoManager) }
            }
            .disabled(!scans.allSatisfy { PendingScanStatus($0).canRescan })
            Button("Dismiss", role: .destructive) {
                undoOffer = PendingScanActions.dismiss(scans, in: modelContext, undoManager: undoManager)
                selection.removeAll()
            }
        } else if !references.isEmpty {
            Button("Show Details…") { showDetails(references[0]) }
                .disabled(items.count != 1)
            Button("Add to My Foods", systemImage: "plus") { _ = addToMyFoods(references) }
        } else if let result = items.lazy.compactMap(restaurant(for:)).first {
            Button("Add to My Foods…", systemImage: "plus") { choose(result) }
                .disabled(items.count != 1)
                .accessibilityIdentifier("restaurant-add")
        } else {
            Button("Edit…") { sheet = chosen.first.map(FoodSheet.edit(_:)) }
                .disabled(items.count != 1)
        }
        if !chosen.isEmpty {
            Button(Favorites.title(for: chosen), systemImage: Favorites.systemImage(for: chosen)) {
                Favorites.toggle(chosen, in: modelContext, undoManager: undoManager)
            }
        } else if !references.isEmpty {
            Button("Add to Favourites", systemImage: "star") {
                ReferenceFoodActions.favorite(references, in: modelContext, undoManager: undoManager)
            }
        }
        // Hidden with no photo; disabled for several items. Only the
        // first item's photos are loaded, to keep the menu quick.
        if let photos = previewRequest(for: items.first) {
            Button(photos.photos.count > 1 || items.count > 1 ? String(localized: "Show Photos") : String(localized: "Show Photo"), systemImage: "photo") {
                photoPreview = previewRequest(for: items.first)
            }
            .disabled(items.count != 1)
            .accessibilityIdentifier("show-photos")
        }
        if items.count == 1, let recipe = chosen.first, recipe.isRecipe {
            ShareRecipeButton(recipe: recipe)
        }
        if chosen.count >= 2 {
            Button("Merge Foods…", systemImage: "arrow.triangle.merge") { merge(chosen) }
                .accessibilityIdentifier("merge-foods")
        }
        if !chosen.isEmpty {
            Button("Delete", role: .destructive) { requestDelete(chosen) }
        }
    }

    /// Double-click or Return (and a tap where the list has a primary
    /// action): a food opens its editor, a scan its review, and a
    /// reference food its details.
    private func openItem(_ items: Set<FoodListItem>) {
        guard items.count == 1, let item = items.first else { return }
        if let scan = scan(for: item) {
            review(scan)
        } else if let food = food(for: item) {
            sheet = .edit(food)
        } else if let reference = reference(for: item) {
            showDetails(reference)
        } else if let result = restaurant(for: item) {
            choose(result)
        }
    }

    /// A restaurant food with a matching copy opens that food. Others are
    /// confirmed first.
    private func choose(_ result: RestaurantMenuSearch.Result) {
        switch result.start(in: modelContext) {
        case .use(let food): sheet = .edit(food)
        case .confirm(let food): sheet = .restaurantFood(food)
        case .gone: restaurantResults.removeMenu(result.menuIdentifier)
        }
    }

    /// Does what the confirmation's user chose. A new food opens in its
    /// editor, as a copied reference food does; one that was there already
    /// is selected.
    private func finish(_ confirmed: RestaurantFoodToConfirm, _ use: RestaurantFoodUse) {
        guard let done = confirmed.apply(use, in: modelContext, undoManager: undoManager) else {
            sheet = nil
            return
        }
        switch use {
        case .add, .addAsNew:
            selection = [.food(done.food.persistentModelID)]
            sheet = .edit(done.food)
        case .update, .existing:
            sheet = nil
            select(done.food)
            undoOffer = done.offer
        }
    }

    /// Food > Add to My Foods: the selected reference foods, else the one
    /// selected restaurant food.
    private var addTarget: ReferenceTarget? {
        let references = selectedReferences
        if !references.isEmpty { return ReferenceTarget { _ = addToMyFoods(references) } }
        guard sheet == nil, selection.count == 1, let result = selectedRestaurantFoods.first else { return nil }
        return ReferenceTarget(asksFirst: true) { choose(result) }
    }

    /// Where the inspector is available, a reference food's details show
    /// there; otherwise they open in a sheet.
    private func showDetails(_ reference: ReferenceFood) {
        if usesInspector {
            selection = [.reference(reference.id)]
            inspectorShown = true
        } else {
            sheet = .reference(reference)
        }
    }

    /// Whether the list has a primary action. On iOS with the inspector
    /// and outside edit mode a tap selects the row instead (which also
    /// keeps edit mode's multiple selection for Merge).
    private var usesPrimaryAction: Bool {
        #if os(iOS)
        !(usesInspector && !editMode.isEditing)
        #else
        true
        #endif
    }

    private var listPrimaryAction: ((Set<FoodListItem>) -> Void)? {
        if !usesPrimaryAction { return nil }
        return { items in openItem(items) }
    }

    /// The inspector's content for the selection.
    @ViewBuilder
    private var inspector: some View {
        let chosen = selectedFoods
        let references = selectedReferences
        let restaurantFoods = selectedRestaurantFoods
        // Count what's shown: a reference food stays selected after the
        // search changes, and scans hide while searching.
        let shownCount = chosen.count + references.count + restaurantFoods.count
            + shownScans.count(where: { selection.contains(.pendingScan($0.persistentModelID)) })
        if shownCount > 1 {
            InspectorMultipleSelection(count: shownCount)
        } else if let food = chosen.first {
            FoodInspector(food: food) { sheet = .edit(food) }
                .id(food.persistentModelID)
        } else if let reference = references.first {
            ReferenceFoodInspector(food: reference) { _ = addToMyFoods([reference]) }
                .id(reference.id)
        } else if let result = restaurantFoods.first {
            RestaurantFoodInspector(result: result) { choose(result) }
                .id(result.id)
        } else {
            InspectorEmptyState(hint: "Select a food to see its details.")
        }
    }

    private func food(for item: FoodListItem) -> Food? {
        guard case .food(let id) = item else { return nil }
        return foods.first { $0.persistentModelID == id }
    }

    private func scan(for item: FoodListItem) -> PendingScan? {
        guard case .pendingScan(let id) = item else { return nil }
        return pendingScans.first { $0.persistentModelID == id }
    }

    /// The photos of a food, recipe or pending scan, or nil with none.
    private func previewRequest(for item: FoodListItem?) -> PhotoPreviewRequest? {
        guard let item else { return nil }
        if let scan = scan(for: item) {
            return .scan(front: scan.frontPhotoData, panel: scan.panelPhotoData)
        }
        if let food = food(for: item) {
            return .food(name: food.name, front: food.thumbnailData, panel: food.panelPhotoData)
        }
        return nil
    }

    /// The photos of the one selected item, for Quick Look Photo and Space.
    private var selectedPhotoRequest: PhotoPreviewRequest? {
        selection.count == 1 ? previewRequest(for: selection.first) : nil
    }

    /// File > Quick Look Photo for the one selected item with a photo, while
    /// no sheet is shown. It stays equal while the selection does.
    private var quickLookPhotoAction: QuickLookPhotoAction? {
        guard sheet == nil, selection.count == 1, let item = selection.first,
              previewRequest(for: item) != nil else { return nil }
        return QuickLookPhotoAction(id: item) { photoPreview = previewRequest(for: item) }
    }

    private func review(_ scan: PendingScan?) {
        guard let scan, PendingScanStatus(scan).canReview else { return }
        sheet = .reviewScan(scan)
    }

    private func reference(for item: FoodListItem) -> ReferenceFood? {
        guard case .reference(let id) = item else { return nil }
        return referenceFoods.first { $0.id == id }
    }

    private func restaurant(for item: FoodListItem) -> RestaurantMenuSearch.Result? {
        guard case .restaurant(let id) = item else { return nil }
        return restaurantFoods.first { $0.id == id }
    }

    /// Copies `references` as one undoable change and selects the copies,
    /// which take the reference rows' place in the list.
    private func addToMyFoods(_ references: [ReferenceFood]) -> [Food] {
        let copies = ReferenceFoodActions.addToMyFoods(references, in: modelContext, undoManager: undoManager)
        selection = Set(copies.map { FoodListItem.food($0.persistentModelID) })
        return copies
    }

    private func merge(_ foods: [Food]) {
        guard foods.count >= 2 else { return }
        sheet = .merge(foods)
    }

    /// Selects the food a scan or merge ended with, leaving edit mode.
    private func select(_ food: Food) {
        searchText = ""
        if !food.isFavorite {
            favoritesOnly = false
        }
        selection = [.food(food.persistentModelID)]
        #if os(iOS)
        editMode = .inactive
        #endif
    }

    /// Edit mode's bottom-bar Merge button, with the selected count.
    private var mergeBarTitle: String {
        let count = selectedFoods.count
        return count >= 2 ? String(localized: "Merge \(count) Foods…") : String(localized: "Merge Foods…")
    }

    /// Every Foods delete route (swipe, context menu, Edit > Delete and
    /// ⌫): deletes at once, or asks first when a recipe contains one of
    /// the foods or one has been logged (`FoodDeletionImpact`). Scans
    /// chosen with them are dismissed in the same change.
    private func requestDelete(_ foods: [Food], scans: [PendingScan] = []) {
        let impact = RecipeStore.deletionImpact(of: foods, in: modelContext)
        if impact.needsConfirmation {
            pendingDeletion = PendingFoodDeletion(foods: foods, scans: scans, impact: impact)
        } else {
            delete(foods, scans: scans)
        }
    }

    /// Recipes that contained a deleted food keep it as a deleted
    /// ingredient, and logged entries keep their snapshots.
    private func delete(_ foods: [Food], scans: [PendingScan] = []) {
        let live = foods.filter { !$0.isDeleted }
        let liveScans = scans.filter { !$0.isDeleted }
        guard !live.isEmpty || !liveScans.isEmpty else { return }
        // Read before deleting: a deleted model's values are gone.
        let names = live.map(\.name)
        modelContext.edit(undoManager: undoManager) {
            for scan in liveScans { scan.dismiss(in: modelContext) }
            RecipeStore.delete(live, in: modelContext)
        }
        selection.removeAll()
        if let name = names.first, names.count == 1 {
            undoOffer = UndoOffer.after(
                actionName: String(localized: "Delete Food"),
                message: String(localized: "Deleted \(name)"),
                undoManager: undoManager
            )
        } else if names.count > 1 {
            undoOffer = UndoOffer.after(
                actionName: String(localized: "Delete Foods"),
                message: String(localized: "Deleted \(names.count) Foods"),
                undoManager: undoManager
            )
        } else {
            undoOffer = PendingScanActions.offer(dismissing: liveScans.count, undoManager: undoManager)
        }
    }
}

/// Foods waiting for the in-use confirmation, with what it names.
private struct PendingFoodDeletion: Identifiable {
    let id = UUID()
    let foods: [Food]
    let scans: [PendingScan]
    let impact: FoodDeletionImpact<PersistentIdentifier>
    /// "Delete Oikos Yogurt?", or "Delete 3 foods?". Read when the question
    /// opens: a food deleted meanwhile (another window, sync) has no name.
    let title: String

    @MainActor
    init(foods: [Food], scans: [PendingScan], impact: FoodDeletionImpact<PersistentIdentifier>) {
        self.foods = foods
        self.scans = scans
        self.impact = impact
        if foods.count == 1, let food = foods.first {
            title = String(localized: "Delete \(food.name)?")
        } else {
            title = String(localized: "Delete \(foods.count) foods?")
        }
    }

    /// "Delete Food", or "Delete 3 Foods".
    var buttonTitle: String {
        foods.count == 1 ? String(localized: "Delete Food") : String(localized: "Delete \(foods.count) Foods")
    }

    /// What uses the foods, then what they keep: "It’s in 2 recipes and
    /// has been logged 14 times. Recipes and your log keep its nutrition
    /// values."
    var message: String {
        let recipes = impact.recipeCount
        let logged = impact.loggedCount
        let message: AttributedString = switch (recipes > 0, logged > 0, foods.count == 1) {
        case (true, true, true):
            AttributedString(localized: "It’s in ^[\(recipes) recipe](inflect: true) and has been logged ^[\(logged) time](inflect: true). Recipes and your log keep its nutrition values.")
        case (true, false, true):
            AttributedString(localized: "It’s in ^[\(recipes) recipe](inflect: true). Recipes keep its nutrition values.")
        case (false, _, true):
            AttributedString(localized: "It has been logged ^[\(logged) time](inflect: true). Your log keeps its nutrition values.")
        case (true, true, false):
            AttributedString(localized: "These foods are in ^[\(recipes) recipe](inflect: true) and have been logged ^[\(logged) time](inflect: true). Recipes and your log keep their nutrition values.")
        case (true, false, false):
            AttributedString(localized: "These foods are in ^[\(recipes) recipe](inflect: true). Recipes keep their nutrition values.")
        case (false, _, false):
            AttributedString(localized: "These foods have been logged ^[\(logged) time](inflect: true). Your log keeps their nutrition values.")
        }
        return String(message.characters)
    }
}

private enum FoodSheet: Identifiable {
    case new(FoodDraft)
    case editFood(Food)
    /// Scan Food, with any photos already chosen (dropped, pasted or
    /// imported).
    case scan(images: [CGImage])
    case reviewScan(PendingScan)
    case newRecipe
    case importRecipe
    /// The review of a shared recipe file.
    case reviewSharedRecipe(SharedRecipeImport)
    case editRecipe(Food)
    case merge([Food])
    case reference(ReferenceFood)
    /// A restaurant food to confirm before it's added.
    case restaurantFood(RestaurantFoodToConfirm)
    /// The restaurant menu import: with a PDF or link to read at once, or
    /// into a saved restaurant.
    case importMenu(reading: RestaurantImportRequest? = nil, into: RestaurantMenu? = nil)

    /// The editor for `food`: the recipe editor for a recipe, otherwise the
    /// food form.
    static func edit(_ food: Food) -> FoodSheet {
        food.isRecipe ? .editRecipe(food) : .editFood(food)
    }

    var id: AnyHashable {
        switch self {
        case .new(let draft): AnyHashable("new-\(draft.name)")
        case .editFood(let food), .editRecipe(let food): AnyHashable(food.persistentModelID)
        case .scan: AnyHashable("scan")
        case .reviewScan(let scan): AnyHashable(scan.persistentModelID)
        case .newRecipe: AnyHashable("newRecipe")
        case .importRecipe: AnyHashable("importRecipe")
        case .reviewSharedRecipe(let shared): AnyHashable(shared.id)
        case .merge(let foods): AnyHashable(foods.map(\.persistentModelID))
        case .reference(let food): AnyHashable("reference-\(food.id)")
        case .restaurantFood(let food): AnyHashable("restaurant-\(food.id)")
        // By request, so another file gets a new sheet, which reads it.
        case .importMenu(let request, let restaurant):
            AnyHashable([AnyHashable("importMenu"), AnyHashable(request), AnyHashable(restaurant?.persistentModelID)])
        }
    }

    /// The existing foods the sheet shows.
    var foods: [Food] {
        switch self {
        case .new, .scan, .reviewScan, .newRecipe, .importRecipe, .reviewSharedRecipe, .reference, .restaurantFood, .importMenu: []
        case .editFood(let food), .editRecipe(let food): [food]
        case .merge(let foods): foods
        }
    }
}

/// A row in the Foods list: one of the user's foods, a restaurant or
/// reference food shown while searching, or a scan to review.
private enum FoodListItem: Hashable {
    case food(PersistentIdentifier)
    case reference(String)
    /// A saved menu's food, by its item ID.
    case restaurant(String)
    /// The row that opens the Restaurants list; never selected.
    case restaurants
    /// A scan in To Review.
    case pendingScan(PersistentIdentifier)
}

/// The New Food form, used by the Foods toolbar and File > New Food.
struct NewFoodSheet: View {
    var draft = FoodDraft()
    /// The presenting window's undo manager, from a sheet whose own may not
    /// be its window's on macOS (Add Food). Else the environment's.
    var windowUndoManager: UndoManager?
    /// Called with the saved food (Add Food goes on to its amount).
    var onSaved: (Food) -> Void = { _ in }
    /// Closes the sheet and shows a food the user already has, for the
    /// form's Show Food. Without it the form doesn't look for one.
    var showExisting: ((Food) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var environmentUndoManager

    var body: some View {
        FoodForm(title: String(localized: "New Food"), draft: draft, showExisting: showExisting) { draft in
            let undoManager = windowUndoManager ?? environmentUndoManager
            // A plain new food is inserted directly: no recipe contains it
            // yet.
            let food = modelContext.edit(undoManager: undoManager) {
                let food = draft.makeFood()
                modelContext.insert(food)
                return food
            }
            undoManager?.setActionName(String(localized: "New Food"))
            onSaved(food)
        }
    }
}

/// The editor for one of the user's foods, used by Foods and the
/// logged-food editor: the recipe editor for a recipe, otherwise the food
/// form.
struct EditFoodSheet: View {
    let food: Food
    /// The presenting window's undo manager, which records the save.
    let undoManager: UndoManager?

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        if food.isRecipe {
            RecipeEditor(recipe: food, undoManager: undoManager)
        } else {
            FoodForm(
                title: String(localized: "Edit Food"),
                draft: FoodDraft(food: food),
                discardTitle: String(localized: "Discard your changes to this food?"),
                addsBarcodeTo: food.persistentModelID
            ) { draft in
                // Recipes containing the food are recalculated, and a
                // barcode added in the form is kept, in the same undoable
                // change.
                modelContext.edit(undoManager: undoManager) {
                    draft.apply(to: food)
                    if food.barcode == nil, let gtin = draft.barcode.flatMap({ GTIN($0) }) {
                        BarcodeFoodStore.keep(gtin, on: food, in: modelContext)
                    }
                    RecipeStore.foodDidChange(food, in: modelContext)
                }
            }
        }
    }
}

private struct FoodRow: View {
    let food: Food
    let energyUnit: EnergyUnit

    var body: some View {
        HStack(spacing: 10) {
            if let thumbnail = food.thumbnailData {
                FoodThumbnail(data: thumbnail, name: food.name, label: food.isRecipe ? "Recipe photo" : "Product photo")
            }
            details
            if food.isFavorite {
                Spacer()
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel("Favourite")
                    .accessibilityIdentifier("food-favorite-\(food.name)")
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(food.name)
            HStack(spacing: 4) {
                if food.isRecipe {
                    // The summary says "Recipe", so the icon isn't read out.
                    Image(systemName: "fork.knife")
                        .accessibilityHidden(true)
                }
                if let brand = food.brand {
                    Text(brand)
                    Text(verbatim: "·")
                }
                Text(food.energySummary(in: energyUnit))
                if food.isRecipe, let rating = RecipeRating.normalized(food.rating) {
                    Text(verbatim: "· ★ \(rating)")
                        .accessibilityLabel("Rated \(rating) of 5")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            StaleIngredientsWarning(recipe: food)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("food-row-\(food.name)")
    }
}

extension Food {
    /// Energy per the label's basis in the user's unit, for example
    /// "110 kcal per ⅔ cup (29 g)", or for a recipe "Recipe · 4 servings ·
    /// 350 kcal per serving".
    func energySummary(in energyUnit: EnergyUnit) -> String {
        let energy = nutrients[.energy].map { energyUnit.format(kilocalories: $0) } ?? String(localized: "Energy unknown")
        if let servings = recipeServings {
            let count = servings == 1 ? String(localized: "1 serving") : String(localized: "\(servings.formatted()) servings")
            return String(localized: "Recipe · \(count) · \(energy) per serving")
        }
        return switch labelBasis {
        case .serving(let serving): String(localized: "\(energy) per \(serving.name)")
        case .per100Grams: String(localized: "\(energy) per 100 g")
        case .per100Milliliters: String(localized: "\(energy) per 100 ml")
        }
    }

    /// How often the food was logged: "Logged 3 times".
    var loggedDescription: String {
        switch loggedEntryCount {
        case 0: String(localized: "Never logged")
        case 1: String(localized: "Logged once")
        case let count: String(localized: "Logged \(count) times")
        }
    }
}

/// The product photo kept from a label scan, or a recipe's photo, decoded
/// off the row's body.
struct FoodThumbnail: View {
    let data: Data
    let name: String
    /// What VoiceOver calls the photo: a recipe's is a dish, not a product.
    var label: LocalizedStringKey = "Product photo"
    /// Prefixes the accessibility identifier, so another list (the scan
    /// review's duplicates) doesn't reuse the Foods list's identifiers.
    var identifierPrefix = "food-thumbnail"
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .frame(width: 40, height: 40)
        .clipShape(.rect(cornerRadius: 6))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityIdentifier("\(identifierPrefix)-\(name)")
        .task(id: data) {
            image = LabelImage.load(data: data, maxPixelSize: 120)
        }
    }
}
