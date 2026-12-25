import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Meals for one day, with day navigation: the Log. Today shows the same
/// view in its Today mode, so the two share every editing path.
///
/// On the Mac and on iPad in regular width, entries and meal headers are
/// selectable, and the inspector edits the selected entry's amount or
/// meal's time, type and note in place. On iPhone and compact iPad, those
/// edits use sheets.
struct LogView: View {
    /// What the view is.
    enum Mode: Equatable {
        /// The Log: any day, with day navigation.
        case log
        /// Today: `day`'s meals between its calorie summary and its
        /// nutrients, with no day navigation. `SectionView` rebuilds it
        /// when the date changes.
        case today(LoggedDay)
    }

    let mode: Mode
    @Binding var newItem: NewItem?
    /// The window's Show/Hide Inspector choice.
    @Binding var inspectorShown: Bool

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    /// Whether the window has room for the inspector, which then replaces
    /// the Edit Amount and Edit Meal sheets.
    @Environment(\.inspectorAvailable) private var usesInspector
    #if os(macOS)
    @Environment(\.openSettings) private var openSettingsWindow
    @Environment(SettingsSelection.self) private var settingsSelection: SettingsSelection?
    #endif

    @State private var day: LoggedDay
    /// Today as of the last day change, to tell whether `day` was showing
    /// today when the date moved on.
    @State private var lastToday = LoggedDay.today
    @State private var sheet: LogSheet?
    /// Selected entries and meals, where the inspector is available.
    @State private var selection = Set<LogSelection>()
    /// The banner at the bottom: Log Again's confirmation, or Undo after
    /// a delete (iOS). One slot, so the newest replaces the other.
    @State private var banner: LogBanner?
    /// The meal Delete Meal… asks about.
    @State private var mealToDelete: Meal?
    /// The entry an editor sheet's Delete from Log deletes, once the sheet
    /// has closed.
    @State private var entryToDelete: PersistentIdentifier?
    /// Counts drops, so every meal clears its drop highlight after one.
    @State private var dropCount = 0
    /// Unsaved meals added with + or changed with Edit Meal…, for `day`.
    /// UI state only: a meal is stored with its first food, and these are
    /// dropped when the day changes or the window closes.
    @State private var addedMeals: [EmptyMeal] = []
    /// The inspector field to focus, set by an "open for editing" action.
    @State private var pendingFocus: LogInspectorField?
    /// Whether an inspector field has focus: ⌘C and ⌘V then copy and paste
    /// its text, not meals.
    @State private var isEditingInInspector = false
    /// Set when an inspector edit moves the selected meal to another day,
    /// so the Log follows it there and keeps it selected.
    @State private var followingSelectedMeal = false
    /// For empty meals the inspector changed from a type's empty meal to an
    /// added one: the new ID's first ID. It keys the inspector, so the
    /// change doesn't rebuild it and take focus from the field being edited.
    @State private var emptyMealOrigins: [EmptyMeal.ID: EmptyMeal.ID] = [:]

    init(mode: Mode = .log, newItem: Binding<NewItem?>, inspectorShown: Binding<Bool>) {
        self.mode = mode
        _newItem = newItem
        _inspectorShown = inspectorShown
        switch mode {
        case .log: _day = State(initialValue: .today)
        case .today(let day): _day = State(initialValue: day)
        }
    }

    private var isToday: Bool { mode != .log }

    /// Whether File > Add Food to ‹Meal›… acts here: on Today only on the
    /// Mac. On iOS, where every visited tab stays alive, publishing it from
    /// Today hung the app on a switch back to Today: the action holds a
    /// closure, so each redraw published a new value, which redrew the tabs
    /// and their toolbars, and so on without end.
    private var publishesAddFood: Bool {
        #if os(iOS)
        !isToday
        #else
        true
        #endif
    }

    var body: some View {
        DayMealsList(
            day: day,
            addedMeals: addedMeals.filter { $0.day == day },
            selection: $selection,
            selectable: usesInspector,
            actions: actions,
            leading: todaySummary,
            trailing: todayNutrients
        )
            .safeAreaInset(edge: .top, spacing: 0) {
                // Today has no day navigation: it's always today.
                if !isToday {
                    VStack(spacing: 0) {
                        DayNavigationBar(day: $day)
                        DayCalorieSummaryLine(day: day)
                            .padding(.horizontal)
                            .padding(.bottom, 8)
                    }
                    .background(.bar)
                }
            }
            .overlay(alignment: .bottom) {
                // Goes by itself after a few seconds (`ActionBanner`), or
                // when the user moves to another day.
                if let banner {
                    bannerView(banner)
                        .padding()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.default, value: banner)
            .navigationTitle(isToday ? AppSection.today.title : AppSection.log.title)
            #if os(iOS)
            // A large title scrolls under the day-navigation inset and is
            // hidden by it, so Log uses the inline title. Today has no inset.
            .navigationBarTitleDisplayMode(isToday ? .automatic : .inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    if isToday {
                        // Today's tip is on its figures: one tip a screen.
                        addMenu
                    } else {
                        addMenu
                            .screenTip(LogTip.init)
                    }
                }
            }
            .sectionInspector(isPresented: $inspectorShown) { inspector }
            // Today is always today, so ⌘[ and ⌘] stay disabled there.
            .focusedSceneValue(\.logDay, isToday ? nil : $day)
            .focusedSceneValue(\.logSelectionActions, selectionActions)
            // File > Add Food to ‹Meal›…: the + menu's.
            .focusedSceneValue(\.logAddFood, publishesAddFood ? addFoodAction : nil)
            // Withheld while a sheet is open or an inspector field has
            // focus, so ⌘X, ⌘C and ⌘V in text fields stay with the
            // system's Cut, Copy and Paste.
            .focusedSceneValue(\.logPasteboard, sheet == nil && !isEditingInInspector ? logPasteboard : nil)
            .focusedFavoriteTarget(selectedFoods, context: modelContext, undoManager: undoManager)
            .onChange(of: day) {
                if followingSelectedMeal {
                    followingSelectedMeal = false
                } else {
                    selection.removeAll()
                }
                addedMeals.removeAll()
                emptyMealOrigins.removeAll()
                banner = nil
            }
            // A selection made where the inspector was available would
            // otherwise stay behind the compact list (iPad Split View),
            // still driving ⌘D and ⌘C.
            .onChange(of: usesInspector) { _, available in
                if !available { selection.removeAll() }
            }
            // The only sheet on this screen: meal sections ask for theirs
            // through `present`, because nested sheet modifiers don't
            // reliably present on macOS.
            .sheet(item: $sheet, onDismiss: deleteEditedEntry) { sheet in
                Group {
                    switch sheet {
                    case .newMeal:
                        // Save goes on to Add Food for the meal, so it's
                        // stored with its first food.
                        MealForm(day: day) { [day] draft in addFood(toNewMeal: draft, on: day) }
                    case .addEntry(let meal): EntryForm(meal: meal, undoManager: undoManager)
                    case .quickCalories(let meal):
                        // An empty meal, once saved with the entry, fills its
                        // type's slot itself.
                        QuickCaloriesSheet(destination: EntryDestination(meal), undoManager: undoManager) { _ in
                            if case .empty(let empty) = meal { addedMeals.removeAll { $0.id == empty.id } }
                        }
                    case .editMeal(let meal): MealForm(meal: meal, undoManager: undoManager)
                    case .editEntry(let entry):
                        if entry.isQuickCalories {
                            QuickCaloriesEditSheet(entry: entry) { closeAndDelete(entry) }
                        } else {
                            EntryAmountEditor(entry: entry, unsavedMeals: unsavedMeals, moved: followMoved) { closeAndDelete(entry) }
                        }
                    case .addToEmptyMeal(let meal):
                        // Once saved, the meal fills its type's slot itself.
                        EntryForm(emptyMeal: meal, undoManager: undoManager) { addedMeals.removeAll { $0.id == meal.id } }
                    case .editEmptyMeal(let meal):
                        MealForm(emptyMeal: meal) { draft in _ = update(meal, with: draft) }
                    case .saveAsRecipe(let start):
                        // Saves through RecipeStore in the window's undo; the
                        // meal is unchanged.
                        RecipeEditor(recipe: nil, start: start, undoManager: undoManager)
                    #if os(iOS)
                    case .goals:
                        SettingsView(initialPane: .myGoals)
                            .uiTestColorScheme()
                    #endif
                    }
                }
                // Menu commands and a tapped reminder wait for it to close.
                .countsAsOpenForm()
            }
            // And while one sheet hands over to the next (New Meal's Save
            // to Add Food), when neither's content is on screen.
            .countsAsOpenForm(while: sheet != nil)
            // Here, not on the meal's section: presented from a List row,
            // the dialog's delete on macOS left the window's Undo disabled
            // (issue #256).
            .confirmationDialog(
                "Delete this meal and its foods?",
                isPresented: Binding(get: { mealToDelete != nil }, set: { if !$0 { mealToDelete = nil } }),
                presenting: mealToDelete
            ) { meal in
                Button("Delete Meal", role: .destructive) { deleteMeal(meal) }
            }
            .onNewItem(.meal, request: $newItem) { sheet = .newMeal }
            // Food > Log Quick Calories…: for the selected meal, else the
            // meal Add Food would use now. Like `onNewItem`, it also runs on
            // appear and replaces any open sheet.
            .onNewItem(.quickCalories, request: $newItem) {
                sheet = .quickCalories(selectedPasteTarget ?? addFoodTarget)
            }
            // A meal reminder: Add Food for today's meal of its type, or
            // for a new one. Like `onNewItem`, it also runs on appear.
            // `RootView` hands the tap over only once no form is open in
            // the window (`OpenForms`), so it replaces none.
            .task(id: newItem) {
                guard case .addFood(let type) = newItem else { return }
                newItem = nil
                day = .today
                show(addFoodTarget(for: type, on: .today))
            }
            // The toolbar button sets `sheet`; see `observes(_:)`.
            .observes(sheet == nil)
            // Follow the date past midnight if the Log was showing today;
            // stay on any other day the user picked.
            .onDayChange {
                let today = LoggedDay.today
                if day == lastToday { day = today }
                lastToday = today
            }
    }

    /// Today's and the Log's +: Add Food to the meal for the current hour
    /// first, the frequent action, then Quick Calories… for the same meal,
    /// then New Meal….
    private var addMenu: some View {
        Menu {
            Button("Add Food to \(addFoodTarget.mealType.name)", systemImage: "fork.knife") { addFoodNow() }
                .accessibilityIdentifier("log-add-food")
            Button("Quick Calories…", systemImage: "flame") { sheet = .quickCalories(addFoodTarget) }
                .accessibilityIdentifier("log-quick-calories")
            Button("New Meal…", systemImage: "plus.square.on.square") { sheet = .newMeal }
                .accessibilityIdentifier("add-meal")
        } label: {
            Label("Add", systemImage: "plus")
        }
        .accessibilityIdentifier("log-add-menu")
    }

    /// The meal Add Food goes to, on the day shown: the type for the
    /// current hour (`MealType.default(forHour:)`).
    private var addFoodTarget: LogMeal {
        addFoodTarget(for: MealType.default(forHour: Calendar.current.component(.hour, from: .now)), on: day)
    }

    /// The meal Add Food for `type` goes to on `day`: the day's latest
    /// saved meal of that type (`EmptyMeals.savedMeal`), else a meal of
    /// that type added with +, else that type's empty meal. A meal
    /// reminder picks today's the same way.
    private func addFoodTarget(for type: MealType, on day: LoggedDay) -> LogMeal {
        let saved = (try? Meal.on(day, in: modelContext)) ?? []
        let id = EmptyMeals.savedMeal(for: type, among: saved.map { (id: $0.persistentModelID, type: $0.mealType, time: $0.timestamp) })
        if let meal = saved.first(where: { $0.persistentModelID == id }) {
            return .saved(meal)
        }
        // A meal of that type added with + takes the type's slot: the
        // first in the Log's order, as Move To's shortcut picks it.
        let added = addedMeals.filter { $0.day == day && $0.mealType == type }
        if let first = LogMeal.ordered(saved: [], empty: added, on: day).first {
            return first
        }
        return .empty(.slot(type, on: day))
    }

    /// Opens Add Food for the meal `addFoodTarget` names now: worked out
    /// again when chosen, so a meal deleted since the menu was drawn (or
    /// the hour having moved on) isn't used. An empty meal is saved with
    /// its first food, so cancelling leaves no empty meal.
    private func addFoodNow() {
        show(addFoodTarget)
    }

    /// Opens Add Food for `meal`.
    private func show(_ meal: LogMeal) {
        switch meal {
        case .saved(let saved): sheet = .addEntry(saved)
        case .empty(let empty): sheet = .addToEmptyMeal(empty)
        }
    }

    /// File > Add Food to ‹Meal›… for this window, withheld while a sheet
    /// is open.
    private var addFoodAction: LogAddFoodAction? {
        guard sheet == nil else { return nil }
        return LogAddFoodAction(mealName: addFoodTarget.mealType.name) { addFoodNow() }
    }

    // MARK: Today

    /// Today's calorie summary, above its meals.
    private var todaySummary: AnyView? {
        guard isToday else { return nil }
        return AnyView(TodaySummarySections(day: day, selection: $selection, selectsRows: usesInspector, openSettings: openSettings))
    }

    /// Today's nutrient totals, below its meals.
    private var todayNutrients: AnyView? {
        guard isToday else { return nil }
        return AnyView(TodayNutrientsSection(day: day))
    }

    /// Opens My Goals in Settings, where the goal is set: a sheet on iOS,
    /// the Settings window on the Mac.
    private func openSettings() {
        #if os(iOS)
        sheet = .goals
        #else
        settingsSelection?.pane = .myGoals
        openSettingsWindow()
        #endif
    }

    // MARK: Actions

    private var actions: LogActions {
        LogActions(
            present: present,
            inspect: inspect,
            logAgain: logAgain,
            logMealAgain: logMealAgain,
            favorite: { Favorites.toggle(Self.foods(of: $0), in: modelContext, undoManager: undoManager) },
            copyMeal: copy,
            copy: copy,
            cut: cut,
            paste: paste,
            drop: drop,
            dropCount: dropCount,
            canPaste: { !clipboardEntries.isEmpty },
            isCut: { LogClipboard.shared.content?.isCut($0.persistentModelID) ?? false },
            saveAsRecipe: saveAsRecipe,
            move: move,
            delete: delete,
            confirmDeleteMeal: { mealToDelete = $0 }
        )
    }

    /// Shows a form. Where the inspector is available, Edit Amount… and
    /// Edit Meal… open it instead of a sheet.
    private func present(_ form: LogSheet) {
        if usesInspector, let item = form.inspectorItem {
            inspect(item)
        } else {
            sheet = form
        }
    }

    /// Opens an entry or meal for editing in the inspector: selects it,
    /// shows the inspector and focuses its first field.
    private func inspect(_ item: LogSelection) {
        // Today's goal opens My Goals, where it's changed.
        if item == .summary(.goal) {
            openSettings()
            return
        }
        selection = [item]
        inspectorShown = true
        switch item {
        case .entry: pendingFocus = .amount
        case .meal: pendingFocus = .mealTime
        case .summary: break
        }
    }

    private func logAgain(_ entries: [FoodEntry]) {
        guard !entries.isEmpty else { return }
        let targets = modelContext.edit(undoManager: undoManager) {
            (try? FoodEntry.logAgain(entries, in: modelContext)) ?? []
        }
        undoManager?.setActionName(String(localized: "Log Again"))
        confirm(targets)
    }

    private func logMealAgain(_ meal: Meal) {
        let target = modelContext.edit(undoManager: undoManager) {
            try? meal.logAgain(in: modelContext)
        }
        undoManager?.setActionName(String(localized: "Log Again"))
        confirm(target.map { [$0] } ?? [])
    }

    /// From another day, says where Log Again put things. On today the
    /// change is visible directly.
    private func confirm(_ targets: [Meal]) {
        guard day != .today, !targets.isEmpty else { return }
        let confirmation = LogAgainConfirmation(mealTypes: targets.map(\.mealType))
        banner = .logAgain(confirmation)
        AccessibilityNotification.Announcement(confirmation.message).post()
    }

    @ViewBuilder
    private func bannerView(_ banner: LogBanner) -> some View {
        switch banner {
        case .logAgain(let confirmation):
            ActionBanner(
                id: confirmation.id,
                message: confirmation.message,
                actionTitle: "Show Today",
                identifiers: ("log-again-confirmation", "log-again-show-today")
            ) {
                day = .today
                self.banner = nil
            } dismiss: {
                if self.banner == banner { self.banner = nil }
            }
        case .deleted(let deletion):
            ActionBanner(
                id: deletion.id,
                message: deletion.message,
                systemImage: "trash",
                actionTitle: "Undo",
                identifiers: ("log-deleted", "log-deleted-undo")
            ) {
                self.banner = nil
                undoManager?.undo()
            } dismiss: {
                if self.banner == banner { self.banner = nil }
            }
            // Undo only ever undoes this delete.
            .expiresOnUndoChange(of: undoManager) {
                if self.banner == banner { self.banner = nil }
            }
        }
    }

    // MARK: Clipboard

    private func copy(_ meal: Meal) {
        LogClipboard.shared.content = .copying(meal: meal.persistentModelID)
    }

    private func copy(_ entries: [FoodEntry]) {
        LogClipboard.shared.content = .copying(entries: Self.logOrder(entries))
    }

    /// Only marks the entries: Paste moves them.
    private func cut(_ entries: [FoodEntry]) {
        LogClipboard.shared.content = .cutting(entries: Self.logOrder(entries))
    }

    private static func logOrder(_ entries: [FoodEntry]) -> [PersistentIdentifier] {
        LogClipboardRule.logOrder(entries.compactMap { entry in
            entry.meal.map {
                LogClipboardEntry(id: entry.persistentModelID, mealType: $0.mealType, mealTimestamp: $0.timestamp, createdAt: entry.createdAt)
            }
        })
    }

    /// The entries Paste would use now: the copied meal's, or the copied or
    /// cut entries that still exist. Empty disables Paste. Follows store
    /// changes, so Paste disables once what was copied is deleted.
    private var clipboardEntries: [FoodEntry] {
        LogClipboard.shared.entriesToPaste(in: modelContext)
    }

    /// Paste into `meal`, in one undoable change: copies are re-logged
    /// after its foods, cut foods are moved there (keeping their logged
    /// time) and leave the clipboard. An empty meal is stored together
    /// with its first pasted food.
    private func paste(into meal: LogMeal) {
        guard let content = LogClipboard.shared.content else { return }
        let entries = clipboardEntries
        guard !entries.isEmpty else { return }
        transfer(entries, moving: content.mode == .cut, into: meal)
        if content.clearsAfterPaste {
            LogClipboard.shared.content = nil
        }
    }

    /// Foods dropped on `meal`: moved there, or copied when the drop asked
    /// for a copy (Option held). HealthCore's `LogDropRule` decides; a
    /// plain drop on the foods' own meal changes nothing. Foods deleted
    /// since the drag began are skipped.
    private func drop(_ ids: [PersistentIdentifier], onto meal: LogMeal, copying: Bool) {
        dropCount += 1
        let entries = ids.compactMap { modelContext.liveModel($0, as: FoodEntry.self) }.filter { $0.meal != nil }
        var byID: [PersistentIdentifier: FoodEntry] = [:]
        for entry in entries { byID[entry.persistentModelID] = entry }
        // In the Log's order, as Copy and Cut put them on the clipboard,
        // so copies land in the order they're listed.
        let dragged = Self.logOrder(Array(byID.values)).compactMap { id in byID[id].map { (id: id, meal: $0.meal?.persistentModelID) } }
        let target: PersistentIdentifier? = switch meal {
        case .saved(let saved): saved.persistentModelID
        case .empty: nil
        }
        switch LogDropRule.action(dragging: dragged, onto: target, copying: copying) {
        case .nothing:
            break
        case .move(let ids):
            transfer(ids.compactMap { byID[$0] }, moving: true, into: meal)
        case .copy(let ids):
            transfer(ids.compactMap { byID[$0] }, moving: false, into: meal)
        }
    }

    /// Moves or copies `entries` into `meal` in one undoable change named
    /// "Move" or "Paste", for Paste and for drops. Copies are re-logged
    /// after the meal's foods; moved foods keep their logged time. An empty
    /// meal is stored together with the foods (or they go to a meal of its
    /// type saved meanwhile), and a selection on it follows the stored meal.
    private func transfer(_ entries: [FoodEntry], moving: Bool, into meal: LogMeal) {
        guard !entries.isEmpty else { return }
        let target: Meal? = switch meal {
        case .saved(let saved): saved
        case .empty(let empty): empty.savedMeal(in: modelContext)
        }
        // Moved foods already in the target stay put. When that's all of
        // them nothing changes, so no undo is recorded and the undo
        // manager's last action keeps its name.
        let changes = !moving || target == nil || entries.contains { $0.meal !== target }
        let stored = modelContext.edit(undoManager: undoManager) { () -> Meal? in
            if let target {
                if moving {
                    target.moveIn(entries, in: modelContext)
                } else {
                    target.paste(entries, in: modelContext)
                }
                return target
            } else if case .empty(let empty) = meal {
                return Meal.paste(entries, moving: moving, intoNewMealAt: empty.time(), mealType: empty.mealType, note: empty.note, in: modelContext)
            }
            return nil
        }
        if changes {
            undoManager?.setActionName(moving ? String(localized: "Move") : String(localized: "Paste"))
        }
        if case .empty(let empty) = meal {
            // Now stored, it fills its type's slot itself.
            addedMeals.removeAll { $0.id == empty.id }
            if let stored, selection.remove(.meal(.empty(empty.id))) != nil {
                selection.insert(.meal(.saved(stored.persistentModelID)))
            }
        }
    }

    /// Opens the recipe editor with `entries` of `meal` as ingredients.
    /// Nothing is saved until the editor's Save.
    private func saveAsRecipe(_ meal: Meal, _ entries: [FoodEntry]) {
        guard !entries.isEmpty else { return }
        sheet = .saveAsRecipe(RecipeStart(meal: meal, entries: entries))
    }

    /// New Meal's Save: the unsaved meal is listed, and Add Food opens for
    /// it in place of the Meal form, so the meal is stored with its first
    /// food. Cancelling Add Food leaves it unsaved, as Edit Meal… does.
    private func addFood(toNewMeal draft: MealDraft, on day: LoggedDay) {
        let meal = EmptyMeal.added(draft, on: day)
        addedMeals.append(meal)
        sheet = .addToEmptyMeal(meal)
    }

    /// The window's unsaved meals for the logged-food editor's Meal and
    /// Date fields: the first unsaved meal of a type on a day, and its
    /// removal once a moved food stored it (it then fills its type's slot
    /// itself, as after Move To).
    private var unsavedMeals: UnsavedMeals {
        UnsavedMeals(
            meal: { day, type in
                let added = addedMeals.filter { $0.day == day }
                let id = EmptyMeals.unsavedMeal(
                    for: type,
                    among: added.map { EmptyMeals.UnsavedMeal(id: $0.id, type: $0.mealType, fixedTime: $0.fixedTime) },
                    on: day,
                    timeZone: .current
                )
                return added.first { $0.id == id }
            },
            filled: { meal in addedMeals.removeAll { $0.id == meal.id } }
        )
    }

    /// Edit Meal… on an empty meal. The day's empty meal for a type becomes
    /// an added one with the form's time, which then stays fixed. Returns
    /// the updated meal, whose ID may differ.
    private func update(_ meal: EmptyMeal, with draft: MealDraft) -> EmptyMeal {
        let updated = EmptyMeal.added(draft, on: meal.day, replacing: meal.id)
        if let index = addedMeals.firstIndex(where: { $0.id == meal.id }) {
            addedMeals[index] = updated
        } else {
            addedMeals.append(updated)
        }
        return updated
    }

    /// An editor sheet's Delete from Log: closes the sheet, and
    /// `deleteEditedEntry` deletes once it has gone. The closing sheet still
    /// draws the entry, and a deleted model has no values left to read.
    private func closeAndDelete(_ entry: FoodEntry) {
        entryToDelete = entry.persistentModelID
        sheet = nil
    }

    private func deleteEditedEntry() {
        guard let id = entryToDelete else { return }
        entryToDelete = nil
        // Gone meanwhile (another window, or sync): nothing to delete.
        guard let entry = FoodEntry.withID(id, in: modelContext) else { return }
        delete([entry])
    }

    private func delete(_ entries: [FoodEntry]) {
        // Read before deleting: a deleted model's values are gone.
        let names = entries.map(\.name)
        let ids = entries.map { LogSelection.entry($0.persistentModelID) }
        // Through HealthRecords, so each entry's Health samples are deleted
        // too.
        modelContext.edit(undoManager: undoManager) {
            for entry in entries {
                HealthRecords.delete(entry, in: modelContext)
            }
        }
        selection.subtract(ids)
        // Undo is otherwise shake-only on iPhone. The Mac has Edit > Undo
        // Delete Food and no swipe.
        if !names.isEmpty {
            offerUndo(LogDeletion(names: names), actionName: String(localized: "Delete Food"))
        }
    }

    /// Names the undo the edit just registered and, on iOS, offers it in
    /// the banner (replacing any other banner).
    private func offerUndo(_ deletion: LogDeletion, actionName: String) {
        guard let offer = UndoOffer.after(actionName: actionName, message: deletion.message, undoManager: undoManager)
        else { return }
        banner = .deleted(LogDeletion(id: offer.id, message: offer.message))
    }

    /// Deletes `meal` and its foods, in one undoable change.
    private func deleteMeal(_ meal: Meal) {
        guard !meal.isDeleted else { return }
        // Read before deleting: a deleted model's values are gone.
        let mealName = meal.mealType.name
        // Through HealthRecords, so each entry's Health samples are deleted
        // too.
        modelContext.edit(undoManager: undoManager) {
            HealthRecords.delete(meal, in: modelContext)
        }
        offerUndo(LogDeletion(mealName: mealName), actionName: String(localized: "Delete Meal"))
    }

    // MARK: Inspector

    /// What the inspector shows for the selection: its one item's editor,
    /// how many are selected, or the empty state.
    @ViewBuilder
    private var inspector: some View {
        let items = selection.compactMap(inspected)
        if items.count == 1, case .summary(let row) = items[0] {
            TodaySummaryInspector(day: day, row: row, openSettings: openSettings)
        } else if items.count > 1 {
            InspectorMultipleSelection(count: items.count)
        } else if let item = items.first {
            switch item {
            case .entry(let entry):
                EntryInspector(
                    entry: entry,
                    undoManager: undoManager,
                    pendingFocus: $pendingFocus,
                    isEditingText: $isEditingInInspector,
                    unsavedMeals: unsavedMeals,
                    moved: followMoved
                )
                .id(LogSelection.entry(entry.persistentModelID))
            case .meal(let subject):
                MealInspector(
                    subject: subject,
                    undoManager: undoManager,
                    updateEmptyMeal: updateSelected,
                    savedMealMoved: follow,
                    pendingFocus: $pendingFocus,
                    isEditingText: $isEditingInInspector
                )
                .id(inspectorKey(for: subject))
            case .summary:
                // Handled above: a summary row is only ever inspected alone.
                EmptyView()
            }
        } else if isToday {
            InspectorEmptyState(hint: "Select a row to see where its number came from, a food to change its amount, or a meal to change its time, type or note.")
        } else {
            InspectorEmptyState(hint: "Select a food to change its amount, or a meal to change its time, type or note.")
        }
    }

    /// A selected item the inspector can show.
    private enum InspectedItem {
        case entry(FoodEntry)
        case meal(MealInspector.Subject)
        /// One of Today's figures or summary rows.
        case summary(TodayRow)
    }

    /// Keys the meal inspector by the meal, keeping an empty meal's first ID
    /// when an edit gave it a new one.
    private func inspectorKey(for subject: MealInspector.Subject) -> LogSelection {
        switch subject {
        case .saved(let meal): .meal(.saved(meal.persistentModelID))
        case .empty(let meal): .meal(.empty(emptyMealOrigins[meal.id] ?? meal.id))
        }
    }

    /// The live entry or meal for a selected item, or `nil` once it's gone
    /// (deleted here, by undo or by sync, or an empty meal that was saved).
    private func inspected(_ item: LogSelection) -> InspectedItem? {
        switch item {
        case .entry(let id):
            guard let entry = FoodEntry.withID(id, in: modelContext), entry.meal != nil else { return nil }
            return .entry(entry)
        case .meal(.saved(let id)):
            return Meal.withID(id, in: modelContext).map { .meal(.saved($0)) }
        case .meal(.empty(let id)):
            return emptyMeal(id).map { .meal(.empty($0)) }
        case .summary(let row):
            return .summary(row)
        }
    }

    /// The empty meal with `id` on the day shown, if the Log still shows it.
    private func emptyMeal(_ id: EmptyMeal.ID) -> EmptyMeal? {
        let added = addedMeals.filter { $0.day == day }
        switch id {
        case .added:
            return added.first { $0.id == id }
        case .slot(let type):
            let saved = ((try? Meal.on(day, in: modelContext)) ?? []).map(\.mealType)
            let missing = EmptyMeals.missingTypes(saved: saved, unsaved: added.map(\.mealType))
            return missing.contains(type) ? .slot(type, on: day) : nil
        }
    }

    /// An inspector edit to an empty meal. A type's empty meal becomes an
    /// added one with a new ID, so the selection follows it. An edit
    /// committed as the Log leaves the meal's day is dropped, as unsaved
    /// meals are on a change of day.
    private func updateSelected(_ meal: EmptyMeal, with draft: MealDraft) {
        guard meal.day == day else { return }
        let updated = update(meal, with: draft)
        guard updated.id != meal.id else { return }
        emptyMealOrigins[updated.id] = emptyMealOrigins[meal.id] ?? meal.id
        if selection.remove(.meal(.empty(meal.id))) != nil {
            selection.insert(.meal(.empty(updated.id)))
        }
    }

    /// A stored meal's new time put it on another day: the Log goes there
    /// and keeps it selected. Not when the edit was committed because the
    /// user selected something else.
    private func follow(_ meal: Meal) {
        let target = meal.loggedDay
        // Today stays on today; the meal leaves its list.
        guard !isToday, target != day, selection == [.meal(.saved(meal.persistentModelID))] else { return }
        followingSelectedMeal = true
        day = target
    }

    /// The editor's Meal or Date field moved a food to another day: the Log
    /// goes there (keeping the food selected where rows are selectable), so
    /// the food doesn't silently vanish. Today stays on today.
    private func followMoved(_ entry: FoodEntry, to target: LoggedDay) {
        guard target != day else { return }
        guard !isToday else {
            // It left Today's list: don't leave the Food menu and Edit
            // commands acting on a food that isn't shown.
            selection.remove(.entry(entry.persistentModelID))
            return
        }
        if usesInspector {
            guard selection == [.entry(entry.persistentModelID)] else { return }
            followingSelectedMeal = true
        }
        day = target
    }

    // MARK: Move To

    /// The day's meals, saved and empty, in the Log's order.
    private var dayMeals: [LogMeal] {
        let saved = (try? Meal.on(day, in: modelContext)) ?? []
        let added = addedMeals.filter { $0.day == day }
        let slots = EmptyMeals.missingTypes(saved: saved.map(\.mealType), unsaved: added.map(\.mealType))
            .map { EmptyMeal.slot($0, on: day) }
        return LogMeal.ordered(saved: saved, empty: added + slots, on: day)
    }

    /// Move To: moves `entries` into the day's meal with `id` through
    /// `transfer` (one undoable change named "Move"). A meal gone since the
    /// menu opened (deleted here, in another window or by sync) gets
    /// nothing.
    private func move(_ entries: [FoodEntry], to id: LogMeal.ID) {
        guard let meal = dayMeals.first(where: { $0.id == id }) else { return }
        transfer(entries, moving: true, into: meal)
    }

    // MARK: Selection

    private var selectedEntries: [FoodEntry] {
        selection
            .compactMap { item -> FoodEntry? in
                guard case .entry(let id) = item else { return nil }
                // A fetch, not `model(for:)`: an entry whose insertion was
                // undone while selected has no data left, and reading
                // `meal` from it would crash.
                return FoodEntry.withID(id, in: modelContext)
            }
            .filter { $0.meal != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var selectedFoods: [Food] { Self.foods(of: selectedEntries) }

    /// The foods `entries` logged, each once. Quick calories and entries
    /// whose food was deleted have none.
    fileprivate static func foods(of entries: [FoodEntry]) -> [Food] {
        var seen = Set<PersistentIdentifier>()
        return entries.compactMap(\.food).filter { seen.insert($0.persistentModelID).inserted }
    }

    /// The one meal the selection is in: a selected stored meal, the meal
    /// holding the selected entries, or both when they agree.
    private var selectedMeal: Meal? {
        let meals = selectedSavedMeals + selectedEntries.compactMap(\.meal)
        guard let first = meals.first, meals.allSatisfy({ $0 === first }) else { return nil }
        return first
    }

    /// Selected stored meals (their header rows).
    private var selectedSavedMeals: [Meal] {
        selection.compactMap { item -> Meal? in
            guard case .meal(.saved(let id)) = item else { return nil }
            return Meal.withID(id, in: modelContext)
        }
    }

    private var selectionActions: LogSelectionActions? {
        let entries = selectedEntries
        let meal = selectedMeal
        guard !entries.isEmpty || meal != nil else { return nil }
        var logMealAgain: (() -> Void)?
        if let meal, meal.canLogAgain() {
            logMealAgain = { self.logMealAgain(meal) }
        }
        var saveAsRecipe: (() -> Void)?
        if case .foods(let meal, let foods) = MealRecipeSelection(meals: selectedSavedMeals, entries: entries) {
            saveAsRecipe = { self.saveAsRecipe(meal, foods) }
        }
        return LogSelectionActions(
            logAgain: entries.isEmpty ? nil : { logAgain(entries) },
            logMealAgain: logMealAgain,
            saveAsRecipe: saveAsRecipe,
            // Withheld while a sheet is open, so ⌃⌘1–4 don't move foods
            // behind it.
            moveTo: entries.isEmpty || sheet != nil ? [] : MoveToItem.items(for: entries, meals: dayMeals) { move(entries, to: $0) }
        )
    }

    /// The meal the selection pastes into: the one meal (saved or empty)
    /// that every selected header and food is in.
    private var selectedPasteTarget: LogMeal? {
        let meals = selection.compactMap { item -> LogMeal.ID? in
            switch item {
            case .meal(let id):
                return id
            case .entry(let id):
                guard let entry = FoodEntry.withID(id, in: modelContext), let meal = entry.meal else { return nil }
                return .saved(meal.persistentModelID)
            case .summary:
                return nil
            }
        }
        switch LogClipboardRule.pasteTarget(meals) {
        case .saved(let id)?: return Meal.withID(id, in: modelContext).map(LogMeal.saved)
        case .empty(let id)?: return emptyMeal(id).map(LogMeal.empty)
        case nil: return nil
        }
    }

    /// Edit > Cut, Copy and Paste (⌘X, ⌘C, ⌘V) for the focused window:
    /// Copy and Cut act on the selected foods (Copy on a selected meal when
    /// no foods are selected), and Paste pastes into the selection's meal.
    private var logPasteboard: LogPasteboardActions {
        let entries = selectedEntries
        let meal = entries.isEmpty ? selectedMeal : nil
        var copy: LogPasteboardActions.Item?
        switch LogClipboardRule.copySubject(selectedEntries: entries.count, mealSelected: meal != nil) {
        case .meal?:
            if let meal {
                copy = .init(title: String(localized: "Copy Meal")) { self.copy(meal) }
            }
        case .foods(let count)?:
            copy = .init(title: count == 1 ? String(localized: "Copy Food") : String(localized: "Copy \(count) Foods")) { self.copy(entries) }
        case nil:
            break
        }
        var cut: LogPasteboardActions.Item?
        if case .foods(let count)? = LogClipboardRule.cutSubject(selectedEntries: entries.count) {
            cut = .init(title: count == 1 ? String(localized: "Cut Food") : String(localized: "Cut \(count) Foods")) { self.cut(entries) }
        }
        var paste: LogPasteboardActions.Item?
        if let target = selectedPasteTarget, !clipboardEntries.isEmpty {
            paste = .init(title: String(localized: "Paste into \(target.mealType.name)")) { self.paste(into: target) }
        }
        return LogPasteboardActions(copy: copy, cut: cut, paste: paste)
    }
}

/// What the Log's rows and headers can do, handed down from `LogView`.
private struct LogActions {
    /// Shows a form; Edit Amount… and Edit Meal… open the inspector where
    /// it's available.
    let present: (LogSheet) -> Void
    /// Opens a selectable row for editing in the inspector.
    let inspect: (LogSelection) -> Void
    var logAgain: ([FoodEntry]) -> Void
    let logMealAgain: (Meal) -> Void
    /// Adds the entries' foods to Favourites, or removes them.
    var favorite: ([FoodEntry]) -> Void
    let copyMeal: (Meal) -> Void
    var copy: ([FoodEntry]) -> Void
    /// Marks foods as cut; Paste moves them.
    var cut: ([FoodEntry]) -> Void
    /// Pastes the clipboard into a meal.
    let paste: (LogMeal) -> Void
    /// Dragged foods (their entry IDs) dropped on a meal; `true` asks for
    /// a copy instead of a move.
    let drop: ([PersistentIdentifier], LogMeal, Bool) -> Void
    /// How many drops the Log has taken; a meal's drop highlight clears
    /// when it changes.
    let dropCount: Int
    /// Whether the clipboard has anything to paste. Reads the clipboard,
    /// so a view calling it in its body follows clipboard changes.
    let canPaste: () -> Bool
    /// Whether an entry is cut and not yet pasted, so it shows dimmed.
    let isCut: (FoodEntry) -> Bool
    /// Opens the recipe editor with these foods of the meal (Save as
    /// Recipe…).
    let saveAsRecipe: (Meal, [FoodEntry]) -> Void
    /// Move To: moves foods into one of the day's meals.
    var move: ([FoodEntry], LogMeal.ID) -> Void
    var delete: ([FoodEntry]) -> Void
    /// Delete Meal…: asks, then deletes the meal and its foods.
    let confirmDeleteMeal: (Meal) -> Void

    /// These actions for a context menu's items: an action on foods takes
    /// those of them `current` returns when it's chosen (the ones still
    /// selected, `SelectionMenuTarget`), and does nothing when none are.
    @MainActor
    func acting(on current: @escaping ([FoodEntry]) -> [FoodEntry]) -> LogActions {
        func limited(_ action: @escaping ([FoodEntry]) -> Void) -> ([FoodEntry]) -> Void {
            { entries in
                let now = current(entries)
                if !now.isEmpty { action(now) }
            }
        }
        var actions = self
        actions.logAgain = limited(logAgain)
        actions.favorite = { [favorite] entries in
            let now = current(entries)
            // Only what the item's title says, which was written for
            // `entries`.
            if Favorites.keepsTitle(LogView.foods(of: now), titledFor: LogView.foods(of: entries)) { favorite(now) }
        }
        actions.copy = limited(copy)
        actions.cut = limited(cut)
        actions.delete = limited(delete)
        actions.move = { [move] entries, meal in
            let now = current(entries)
            if !now.isEmpty { move(now, meal) }
        }
        return actions
    }
}

/// The foods Save as Recipe… uses for a Log selection: a whole meal when
/// its header is selected, otherwise the selected foods, which must all be
/// in one meal.
private enum MealRecipeSelection {
    case foods(Meal, [FoodEntry])
    /// The selection is in more than one meal: the item is disabled.
    case spansMeals
    /// No stored meal or food is selected, or the meal has no foods.
    case nothing

    /// - Parameters:
    ///   - meals: selected stored meals (header rows).
    ///   - entries: selected entries, in logged order.
    init(meals: [Meal], entries: [FoodEntry]) {
        let all = meals + entries.compactMap(\.meal)
        guard let meal = all.first else {
            self = .nothing
            return
        }
        guard all.allSatisfy({ $0 === meal }) else {
            self = .spansMeals
            return
        }
        let foods = meals.isEmpty ? entries : meal.sortedEntries
        // Quick calories entries aren't ingredients: with only those (or
        // none) there is nothing to save.
        self = foods.allSatisfy(\.isQuickCalories) ? .nothing : .foods(meal, foods)
    }

    var isAvailable: Bool {
        if case .foods = self { true } else { false }
    }

    var isNothing: Bool {
        if case .nothing = self { true } else { false }
    }
}

/// A selectable row in the Log, where the inspector is available: an entry,
/// a meal's header row (saved or empty), or on Today one of its figures or
/// summary rows.
enum LogSelection: Hashable {
    case entry(PersistentIdentifier)
    case meal(LogMeal.ID)
    /// Today's figures, Calories and Nutrients rows: the inspector explains
    /// them, and nothing else acts on them.
    case summary(TodayRow)

    var isMeal: Bool {
        if case .meal = self { true } else { false }
    }

    var isSummary: Bool {
        if case .summary = self { true } else { false }
    }
}

/// A form the Log screen can show.
private enum LogSheet: Identifiable {
    case newMeal
    case addEntry(Meal)
    case editMeal(Meal)
    case editEntry(FoodEntry)
    case addToEmptyMeal(EmptyMeal)
    case editEmptyMeal(EmptyMeal)
    case saveAsRecipe(RecipeStart)
    /// Quick Calories for a meal, saved or not.
    case quickCalories(LogMeal)
    #if os(iOS)
    /// Settings opened on My Goals, from Today's goal.
    case goals
    #endif

    enum ID: Hashable {
        case newMeal
        case addEntry(PersistentIdentifier)
        case editMeal(PersistentIdentifier)
        case editEntry(PersistentIdentifier)
        case addToEmptyMeal(EmptyMeal.ID)
        case editEmptyMeal(EmptyMeal.ID)
        case saveAsRecipe(UUID)
        case quickCalories(LogMeal.ID)
        #if os(iOS)
        case goals
        #endif
    }

    var id: ID {
        switch self {
        case .newMeal: .newMeal
        case .addEntry(let meal): .addEntry(meal.persistentModelID)
        case .editMeal(let meal): .editMeal(meal.persistentModelID)
        case .editEntry(let entry): .editEntry(entry.persistentModelID)
        case .addToEmptyMeal(let meal): .addToEmptyMeal(meal.id)
        case .editEmptyMeal(let meal): .editEmptyMeal(meal.id)
        case .saveAsRecipe(let start): .saveAsRecipe(start.id)
        case .quickCalories(let meal): .quickCalories(meal.id)
        #if os(iOS)
        case .goals: .goals
        #endif
        }
    }

    /// What the inspector edits in place of this form, if it can.
    var inspectorItem: LogSelection? {
        switch self {
        case .editEntry(let entry): .entry(entry.persistentModelID)
        case .editMeal(let meal): .meal(.saved(meal.persistentModelID))
        case .editEmptyMeal(let meal): .meal(.empty(meal.id))
        case .newMeal, .addEntry, .addToEmptyMeal, .saveAsRecipe, .quickCalories: nil
        #if os(iOS)
        case .goals: nil
        #endif
        }
    }
}

/// A meal in the Log: saved, or empty and not stored yet.
enum LogMeal: Identifiable {
    case saved(Meal)
    case empty(EmptyMeal)

    enum ID: Hashable {
        case saved(PersistentIdentifier)
        case empty(EmptyMeal.ID)
    }

    var id: ID {
        switch self {
        case .saved(let meal): .saved(meal.persistentModelID)
        case .empty(let meal): .empty(meal.id)
        }
    }

    var mealType: MealType {
        switch self {
        case .saved(let meal): meal.mealType
        case .empty(let meal): meal.mealType
        }
    }

    var time: Date {
        switch self {
        case .saved(let meal): meal.timestamp
        case .empty(let meal): meal.time()
        }
    }

    var isSaved: Bool {
        if case .saved = self { true } else { false }
    }

    /// `day`'s meals in the order the Log lists them
    /// (`EmptyMeals.displayOrder`).
    static func ordered(saved: [Meal], empty: [EmptyMeal], on day: LoggedDay) -> [LogMeal] {
        var byID: [ID: LogMeal] = [:]
        for meal in saved.map(LogMeal.saved) + empty.map(LogMeal.empty) { byID[meal.id] = meal }
        let order = EmptyMeals.displayOrder(
            saved: saved.map { EmptyMeals.SavedMeal(id: ID.saved($0.persistentModelID), type: $0.mealType, time: $0.timestamp) },
            empty: empty.map { EmptyMeals.UnsavedMeal(id: ID.empty($0.id), type: $0.mealType, fixedTime: $0.fixedTime) },
            on: day,
            timeZone: .current
        )
        return order.compactMap { byID[$0] }
    }
}

private struct DayMealsList: View {
    let day: LoggedDay
    /// Unsaved meals added with + for this day.
    let addedMeals: [EmptyMeal]
    @Binding var selection: Set<LogSelection>
    /// Whether entries and meal headers are selectable rows (where the
    /// inspector is available). Otherwise a tap on an entry opens its
    /// sheet, and meals have section headers.
    let selectable: Bool
    let actions: LogActions
    /// Sections before the meals and after them: Today's summary and
    /// nutrients. The Log has none.
    let leading: AnyView?
    let trailing: AnyView?
    @Query private var candidates: [Meal]
    @Environment(\.modelContext) private var modelContext

    init(
        day: LoggedDay,
        addedMeals: [EmptyMeal],
        selection: Binding<Set<LogSelection>>,
        selectable: Bool,
        actions: LogActions,
        leading: AnyView?,
        trailing: AnyView?
    ) {
        self.day = day
        self.addedMeals = addedMeals
        _selection = selection
        self.selectable = selectable
        self.actions = actions
        self.leading = leading
        self.trailing = trailing
        _candidates = Query(Meal.candidates(for: day))
    }

    /// Saved meals, added meals, and an empty meal for each type the day
    /// has neither of, in HealthCore's order (`EmptyMeals.displayOrder`):
    /// saved meals by time, empty ones at their set or typical time, so
    /// the order doesn't change as the minutes pass.
    private var meals: [LogMeal] {
        let saved = candidates.filter { $0.loggedDay == day }
        let slots = EmptyMeals.missingTypes(saved: saved.map(\.mealType), unsaved: addedMeals.map(\.mealType))
            .map { EmptyMeal.slot($0, on: day) }
        return LogMeal.ordered(saved: saved, empty: addedMeals + slots, on: day)
    }

    /// Every row that can be selected now.
    private var selectableRows: Set<LogSelection> {
        var rows = Set<LogSelection>()
        for meal in meals {
            rows.insert(.meal(meal.id))
            if case .saved(let saved) = meal {
                for entry in saved.entries ?? [] {
                    rows.insert(.entry(entry.persistentModelID))
                }
            }
        }
        return rows
    }

    @ViewBuilder
    private func section(_ meal: LogMeal) -> some View {
        switch meal {
        case .saved(let meal): MealSection(meal: meal, dayMeals: meals, selectable: selectable, actions: actions)
        case .empty(let meal): EmptyMealSection(meal: meal, selectable: selectable, actions: actions)
        }
    }

    var body: some View {
        if selectable {
            selectableList
        } else {
            List { content }
        }
    }

    @ViewBuilder
    private var content: some View {
        leading
        ForEach(meals) { meal in
            section(meal)
        }
        trailing
    }

    private var selectableList: some View {
        List(selection: $selection) { content }
        #if os(macOS)
        // Food rows are drag items (`logDragItem`). The selected foods go
        // along with a dragged selected row; meal headers carry no item, so
        // they never drag. Mac only: see `MealDropTarget`.
        .dragContainer(for: LogEntryDrag.self, itemID: \.entryID) { ids in
            ids.map { LogEntryDrag(entryID: $0) }
        }
        .dragContainerSelection(selection.compactMap { item -> PersistentIdentifier? in
            if case .entry(let id) = item { id } else { nil }
        })
        // A drag moves by default; Option makes it a copy (`MealDropTarget`).
        .dragConfiguration(DragConfiguration(allowMove: true))
        .contextMenu(forSelectionType: LogSelection.self, menu: menu) { items in
            // Double-click or Return.
            if items.count == 1, let item = items.first { actions.inspect(item) }
        }
        // Deletes the selected entries; a selected meal stays (Delete
        // Meal… asks first).
        .onDeleteCommand { actions.delete(entries(for: selection)) }
        #else
        // No primary action: on iPad a tap selects the row.
        .contextMenu(forSelectionType: LogSelection.self, menu: menu)
        #endif
        // Drop rows that went away: deleted (here, by undo or by sync), or
        // an empty meal saved with its first food. Today's summary rows
        // stay; its inspector copes with a nutrient whose row went away.
        .onChange(of: selectableRows) { _, rows in
            let gone = selection.subtracting(rows).filter { !$0.isSummary }
            if !gone.isEmpty { selection.subtract(gone) }
        }
    }

    /// The context menu for the clicked or selected rows. Its items act on
    /// those of them still selected when chosen (`SelectionMenuTarget`).
    @ViewBuilder
    private func menu(_ items: Set<LogSelection>) -> some View {
        let target = SelectionMenuTarget(items, selection: $selection)
        let chosen = entries(for: items)
        let recipe = MealRecipeSelection(meals: savedMeals(for: items), entries: chosen)
        let actions = self.actions.acting { entries in
            let rows = target.current
            return entries.filter { rows.contains(.entry($0.persistentModelID)) }
        }
        let currentRecipe = {
            let rows = target.current
            return MealRecipeSelection(meals: savedMeals(for: rows), entries: entries(for: rows))
        }
        if !chosen.isEmpty {
            EditEntryButton(entry: chosen[0], actions: actions)
                .disabled(items.count != 1)
            Button("Log Again Today", systemImage: "arrow.uturn.forward") { actions.logAgain(chosen) }
                .accessibilityIdentifier("entry-log-again")
            FavoriteEntriesButton(entries: chosen, actions: actions)
            saveAsRecipeButton(recipe, current: currentRecipe)
            Divider()
            MoveToMenu(entries: chosen, meals: meals, actions: actions)
            EntryClipboardItems(entries: chosen, target: pasteTarget(for: chosen), actions: actions)
            Divider()
            Button("Delete", role: .destructive) { actions.delete(chosen) }
        } else if items.allSatisfy(\.isMeal) {
            if items.count == 1, let item = items.first, case .meal(let id) = item {
                Button("Edit Meal…") { actions.inspect(item) }
                if let meal = meals.first(where: { $0.id == id }) {
                    LogPasteButton(target: meal, actions: actions)
                }
            }
            // Disabled for headers of several meals; absent for an empty
            // meal, which has no foods.
            if !recipe.isNothing {
                saveAsRecipeButton(recipe, current: currentRecipe)
            }
        }
    }

    /// Save as Recipe… for the chosen rows; disabled when they span meals.
    /// `current` gives the foods of the rows still selected when it's
    /// chosen.
    private func saveAsRecipeButton(_ recipe: MealRecipeSelection, current: @escaping () -> MealRecipeSelection) -> some View {
        Button("Save as Recipe…", systemImage: "fork.knife") {
            if case .foods(let meal, let foods) = current() { actions.saveAsRecipe(meal, foods) }
        }
        .disabled(!recipe.isAvailable)
        .accessibilityIdentifier("log-save-as-recipe")
    }

    private func savedMeals(for items: Set<LogSelection>) -> [Meal] {
        items.compactMap { item -> Meal? in
            guard case .meal(.saved(let id)) = item else { return nil }
            return Meal.withID(id, in: modelContext)
        }
    }

    /// The meal the chosen entries paste into: theirs, when they share one.
    private func pasteTarget(for entries: [FoodEntry]) -> LogMeal? {
        let meals = entries.compactMap(\.meal)
        guard meals.count == entries.count else { return nil }
        let id = LogClipboardRule.pasteTarget(meals.map(\.persistentModelID))
        return meals.first { $0.persistentModelID == id }.map(LogMeal.saved)
    }

    private func entries(for items: Set<LogSelection>) -> [FoodEntry] {
        items
            .compactMap { item -> FoodEntry? in
                guard case .entry(let id) = item else { return nil }
                // A fetch, not `model(for:)`: an entry whose insertion was
                // undone while selected has no data left, and reading
                // `meal` from it would crash.
                return FoodEntry.withID(id, in: modelContext)
            }
            .filter { $0.meal != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }
}

private struct MealSection: View {
    let meal: Meal
    /// Every meal of the day, in the Log's order, for Move To.
    let dayMeals: [LogMeal]
    let selectable: Bool
    let actions: LogActions

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    /// The parts of this meal a drag is over; its rows are highlighted
    /// while there are any.
    @State private var dropTargets = Set<MealDropPart>()

    var body: some View {
        Group {
            if selectable {
                // A section header can't be selected, so the header is the
                // section's first row.
                Section {
                    header
                        .mealHeaderRow()
                        .tag(LogSelection.meal(.saved(meal.persistentModelID)))
                        .mealDropTarget(.saved(meal), part: .header, targets: $dropTargets, actions: actions)
                    rows
                }
            } else {
                Section {
                    rows
                } header: {
                    header
                        .mealDropTarget(.saved(meal), part: .header, targets: $dropTargets, actions: actions, highlightsRow: false)
                }
            }
        }
    }

    @ViewBuilder
    private var rows: some View {
        ForEach(meal.sortedEntries) { entry in
            entryRow(entry)
                .mealDropTarget(.saved(meal), part: .entry(entry.persistentModelID), targets: $dropTargets, actions: actions)
        }
        .onDelete { offsets in
            let entries = meal.sortedEntries
            actions.delete(offsets.map { entries[$0] })
        }
        Button("Add Food", systemImage: "plus") { actions.present(.addEntry(meal)) }
            .accessibilityIdentifier("add-entry")
            .mealDropTarget(.saved(meal), part: .addFood, targets: $dropTargets, actions: actions)
    }

    private var header: some View {
        HStack {
            // At accessibility sizes the energy goes under the name and
            // time, so neither is squeezed beside the Meal Actions menu.
            MealHeaderTitle {
                Text("\(meal.mealType.name) · \(meal.timestamp.formatted(date: .omitted, time: .shortened))")
                    .accessibilityIdentifier("meal-header")
            } energy: {
                Text(energyUnit.format(kilocalories: meal.nutrients[.energy] ?? 0))
                    .accessibilityIdentifier("meal-energy-\(meal.mealType.name)")
            }
            Menu("Meal Actions", systemImage: "ellipsis.circle") {
                Button("Edit Meal…") { actions.present(.editMeal(meal)) }
                Button("Log Quick Calories…", systemImage: "flame") { actions.present(.quickCalories(.saved(meal))) }
                    .accessibilityIdentifier("meal-quick-calories")
                if meal.canLogAgain() {
                    Button("Log Meal Again Today", systemImage: "arrow.uturn.forward") { actions.logMealAgain(meal) }
                        .accessibilityIdentifier("meal-log-again")
                }
                Button("Copy Meal", systemImage: "doc.on.doc") { actions.copyMeal(meal) }
                    .accessibilityIdentifier("meal-copy")
                LogPasteButton(target: .saved(meal), actions: actions)
                if meal.sortedEntries.contains(where: { !$0.isQuickCalories }) {
                    Button("Save as Recipe…", systemImage: "fork.knife") { actions.saveAsRecipe(meal, meal.sortedEntries) }
                        .accessibilityIdentifier("meal-save-as-recipe")
                }
                Divider()
                Button("Delete Meal…", role: .destructive) { actions.confirmDeleteMeal(meal) }
            }
            .labelStyle(.iconOnly)
            .fixedSize()
            .accessibilityIdentifier("meal-actions-\(meal.mealType.name)")
        }
    }

    @ViewBuilder
    private func entryRow(_ entry: FoodEntry) -> some View {
        if selectable {
            // Selectable; the list's context menu and double-click act on
            // the selection.
            EntryRow(entry: entry, energyUnit: energyUnit, isCut: actions.isCut(entry))
                // Before the tag, or the Mac's rows can't be selected.
                .logDragItem(entry.persistentModelID)
                .accessibilityIdentifier("entry-row-\(entry.name)")
                .siriEntity(entry)
                .tag(LogSelection.entry(entry.persistentModelID))
        } else {
            Button {
                actions.present(.editEntry(entry))
            } label: {
                EntryRow(entry: entry, energyUnit: energyUnit, isCut: actions.isCut(entry))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("entry-row-\(entry.name)")
            .siriEntity(entry)
            .contextMenu {
                EditEntryButton(entry: entry, actions: actions)
                Button("Log Again Today", systemImage: "arrow.uturn.forward") { actions.logAgain([entry]) }
                    .accessibilityIdentifier("entry-log-again")
                FavoriteEntriesButton(entries: [entry], actions: actions)
                Divider()
                MoveToMenu(entries: [entry], meals: dayMeals, actions: actions)
                EntryClipboardItems(entries: [entry], target: .saved(meal), actions: actions)
                Divider()
                Button("Delete", role: .destructive) { actions.delete([entry]) }
            }
        }
    }
}

/// A Move To item: one of the day's meals that logged foods can move to.
struct MoveToItem: Identifiable {
    let id: LogMeal.ID
    /// The meal's name, with its time when two of the day's meals share it.
    let title: String
    /// For UI tests: "move-to-Lunch", or "move-to-Lunch-2" for a second
    /// Lunch.
    let identifier: String
    /// The meal type whose ⌃⌘ shortcut lands here (Mac Food menu).
    let shortcut: MealType?
    /// The chosen foods are all in this meal already.
    let isCurrent: Bool
    let perform: () -> Void

    /// The items for moving `entries` among `meals` (the day's, in the
    /// Log's order), by HealthCore's `MoveToRule`.
    @MainActor
    static func items(for entries: [FoodEntry], meals: [LogMeal], move: @escaping (LogMeal.ID) -> Void) -> [MoveToItem] {
        let targets = MoveToRule.targets(
            meals: meals.map { MoveToMeal(id: $0.id, type: $0.mealType, time: $0.time, isSaved: $0.isSaved) },
            chosenMeals: entries.compactMap { $0.meal.map { LogMeal.ID.saved($0.persistentModelID) } }
        )
        var seen: [MealType: Int] = [:]
        return targets.map { target in
            let type = target.meal.type
            seen[type, default: 0] += 1
            let count = seen[type]!
            let time = target.meal.time.formatted(date: .omitted, time: .shortened)
            return MoveToItem(
                id: target.meal.id,
                title: target.showsTime ? String(localized: "\(type.name) · \(time)") : type.name,
                identifier: count == 1 ? "move-to-\(type.name)" : "move-to-\(type.name)-\(count)",
                shortcut: target.shortcut,
                isCurrent: target.isCurrent,
                perform: { move(target.meal.id) }
            )
        }
    }
}

/// Move To in a logged food's context menu: the day's other meals, saved
/// and empty, in the Log's order. Choosing one moves the foods there in
/// one undoable change; an empty meal is stored with them.
private struct MoveToMenu: View {
    let entries: [FoodEntry]
    let meals: [LogMeal]
    let actions: LogActions

    var body: some View {
        let items = MoveToItem.items(for: entries, meals: meals) { actions.move(entries, $0) }.filter { !$0.isCurrent }
        Menu("Move To", systemImage: "arrow.right.circle") {
            ForEach(items) { item in
                Button(item.title, action: item.perform)
                    .accessibilityIdentifier(item.identifier)
            }
        }
        .disabled(items.isEmpty)
        .accessibilityIdentifier("entry-move-to")
    }
}

/// Copy, Cut and Paste in a logged food's context menu. Copy and Cut act
/// on `entries`; Paste pastes into `target`, their meal, and is disabled
/// without one (chosen entries in several meals) or with nothing to paste.
private struct EntryClipboardItems: View {
    let entries: [FoodEntry]
    let target: LogMeal?
    let actions: LogActions

    var body: some View {
        Button("Copy", systemImage: "doc.on.doc") { actions.copy(entries) }
            .accessibilityIdentifier("entry-copy")
        Button("Cut", systemImage: "scissors") { actions.cut(entries) }
            .accessibilityIdentifier("entry-cut")
        Button("Paste", systemImage: "doc.on.clipboard") {
            if let target { actions.paste(target) }
        }
        .disabled(target == nil || !actions.canPaste())
        .accessibilityIdentifier("entry-paste")
    }
}

/// Paste in a meal's menu: adds the clipboard's foods to `target`.
private struct LogPasteButton: View {
    let target: LogMeal
    let actions: LogActions

    var body: some View {
        Button("Paste", systemImage: "doc.on.clipboard") { actions.paste(target) }
            .disabled(!actions.canPaste())
            .accessibilityIdentifier("meal-paste")
    }
}

/// An empty meal: Add Food saves it with its first food, and so does
/// Paste. It has no entries to select, copy, log again or delete, so its
/// menu has only Edit Meal… and Paste.
private struct EmptyMealSection: View {
    let meal: EmptyMeal
    let selectable: Bool
    let actions: LogActions

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    /// The parts of this meal a drag is over; its rows are highlighted
    /// while there are any.
    @State private var dropTargets = Set<MealDropPart>()

    var body: some View {
        if selectable {
            Section {
                header
                    .mealHeaderRow()
                    .tag(LogSelection.meal(.empty(meal.id)))
                    .mealDropTarget(.empty(meal), part: .header, targets: $dropTargets, actions: actions)
                addFood
            }
        } else {
            Section {
                addFood
            } header: {
                header
                    .mealDropTarget(.empty(meal), part: .header, targets: $dropTargets, actions: actions, highlightsRow: false)
            }
        }
    }

    private var addFood: some View {
        Button("Add Food", systemImage: "plus") { actions.present(.addToEmptyMeal(meal)) }
            .accessibilityIdentifier("empty-meal-add-\(meal.mealType.name)")
            .mealDropTarget(.empty(meal), part: .addFood, targets: $dropTargets, actions: actions)
    }

    private var header: some View {
        HStack {
            if meal.fixedTime == nil {
                // An empty meal has no time of its own until the user sets
                // one (today the saved meal gets the minute its first food
                // is added, on other days its type's typical time), so it
                // shows only its name, and no energy.
                Text(meal.mealType.name)
                    .accessibilityLabel("\(meal.mealType.name), nothing logged")
                    .accessibilityIdentifier("empty-meal-\(meal.mealType.name)")
                Spacer()
            } else {
                MealHeaderTitle {
                    title(at: .now)
                } energy: {
                    Text(energyUnit.format(kilocalories: 0))
                        // The title already says nothing is logged.
                        .accessibilityHidden(true)
                }
            }
            Menu("Meal Actions", systemImage: "ellipsis.circle") {
                Button("Edit Meal…") { actions.present(.editEmptyMeal(meal)) }
                Button("Log Quick Calories…", systemImage: "flame") { actions.present(.quickCalories(.empty(meal))) }
                    .accessibilityIdentifier("meal-quick-calories")
                LogPasteButton(target: .empty(meal), actions: actions)
            }
            .labelStyle(.iconOnly)
            .fixedSize()
            .accessibilityIdentifier("empty-meal-actions-\(meal.mealType.name)")
        }
    }

    private func title(at now: Date) -> some View {
        let time = meal.time(now: now).formatted(date: .omitted, time: .shortened)
        return Text("\(meal.mealType.name) · \(time)")
            .accessibilityLabel("\(meal.mealType.name), nothing logged, \(time)")
            .accessibilityIdentifier("empty-meal-\(meal.mealType.name)")
    }
}

/// A meal header's title and energy: side by side with the energy at the
/// trailing edge, or, at accessibility text sizes, the energy under the
/// title. Either way it fills the row up to the Meal Actions menu.
private struct MealHeaderTitle<Title: View, Energy: View>: View {
    @ViewBuilder let title: Title
    @ViewBuilder let energy: Energy

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                title
                energy
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            title
            Spacer()
            energy
        }
    }
}

/// A part of a meal that accepts dropped foods.
private enum MealDropPart: Hashable {
    case header
    case entry(PersistentIdentifier)
    case addFood
}

/// Makes one part of a meal (its header, a food's row or Add Food) accept
/// dragged foods: a plain drop moves them into the meal, an Option-drop
/// (Mac, and iPad with a keyboard) copies them, and the drag shows the
/// system's copy badge then. Every part of a meal shares `targets`, so the
/// whole meal stays highlighted as a drag crosses from one part to the next.
///
/// Mac only. On iOS 27 no drop target inside the Log's `List` (on a row,
/// a section header, or the `ForEach`'s insertion drop) receives a drop,
/// though the same drag drops on views outside the List, so the iOS Log
/// offers no drag (Cut and Paste move foods there; issue #192).
private struct MealDropTarget: ViewModifier {
    let meal: LogMeal
    let part: MealDropPart
    @Binding var targets: Set<MealDropPart>
    let actions: LogActions
    /// Whether to tint this row's background while the meal is targeted.
    /// A section header isn't a row, so it has none.
    let highlightsRow: Bool

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .dropDestination(for: LogEntryDrag.self) { items, session in
                targets.removeAll()
                actions.drop(items.map(\.entryID), meal, Self.copies(session.suggestedOperations))
            }
            .dropConfiguration { session in
                DropConfiguration(operation: Self.copies(session.suggestedOperations) ? .copy : .move)
            }
            .onDropSessionUpdated { session in
                switch session.phase {
                case .entering, .active:
                    if !targets.contains(part) { targets.insert(part) }
                case .exiting, .ended, .dataTransferCompleted:
                    targets.remove(part)
                @unknown default:
                    targets.remove(part)
                }
            }
            // A part doesn't always hear the drag leave (the row it started
            // on, or one the drop moved away), so every meal clears its
            // highlight after any drop.
            .onChange(of: actions.dropCount) { targets.removeAll() }
            .listRowBackground(highlightsRow && !targets.isEmpty ? Color.accentColor.opacity(0.2) : nil)
        #else
        content
        #endif
    }

    #if os(macOS)
    /// Whether the drag asks for a copy. Our drags allow copy and move
    /// (`DragConfiguration(allowMove: true)`); holding Option narrows the
    /// system's suggestion to copy alone.
    private static func copies(_ operations: DropOperation.Set) -> Bool {
        operations.contains(.copy) && !operations.contains(.move)
    }
    #endif
}

private extension View {
    /// Makes a selectable food row a drag item of the Log's drag container:
    /// dragging a selected row carries every selected food, an unselected
    /// row only itself. Mac only, like `MealDropTarget`.
    @ViewBuilder
    func logDragItem(_ entryID: PersistentIdentifier) -> some View {
        #if os(macOS)
        draggable(containerItemID: entryID)
        #else
        self
        #endif
    }

    /// Makes this part of `meal` a drop target for dragged foods
    /// (`MealDropTarget`).
    func mealDropTarget(
        _ meal: LogMeal,
        part: MealDropPart,
        targets: Binding<Set<MealDropPart>>,
        actions: LogActions,
        highlightsRow: Bool = true
    ) -> some View {
        modifier(MealDropTarget(meal: meal, part: part, targets: targets, actions: actions, highlightsRow: highlightsRow))
    }

    /// Styles a meal's header row, the first row of its section where meals
    /// are selectable, like a section header.
    func mealHeaderRow() -> some View {
        font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The context menu's edit item: "Edit Amount…", or "Edit Quick Calories…"
/// for a quick entry (which has fields rather than an amount).
private struct EditEntryButton: View {
    let entry: FoodEntry
    let actions: LogActions

    var body: some View {
        if entry.isQuickCalories {
            Button("Edit Quick Calories…") { actions.present(.editEntry(entry)) }
                .accessibilityIdentifier("entry-edit-quick-calories")
        } else {
            Button("Edit Amount…") { actions.present(.editEntry(entry)) }
        }
    }
}

/// Add to or Remove from Favourites in a logged food's context menu, for
/// the foods that were logged. Absent when there are none (`foods(of:)`).
private struct FavoriteEntriesButton: View {
    let entries: [FoodEntry]
    let actions: LogActions

    var body: some View {
        let foods = LogView.foods(of: entries)
        if !foods.isEmpty {
            Button(Favorites.title(for: foods), systemImage: Favorites.systemImage(for: foods)) { actions.favorite(entries) }
                .accessibilityIdentifier("entry-toggle-favorite")
        }
    }
}

private struct EntryRow: View {
    let entry: FoodEntry
    let energyUnit: EnergyUnit
    /// Cut and not yet pasted: dimmed, and VoiceOver says "Cut".
    var isCut = false

    var body: some View {
        if isCut {
            content
                .opacity(0.5)
                .accessibilityValue(Text("Cut"))
        } else {
            content
        }
    }

    /// A quick entry of one plain "serving" reads "Quick Calories · 300
    /// kcal", not "1 serving".
    private var hidesAmount: Bool {
        guard let quick = entry.quickCalories else { return false }
        return quick.servings == 1 && quick.servingName == QuickCalories.defaultServingName
    }

    /// "2 slices" for a quick entry (its serving has no size to show),
    /// else the amount as lists show it.
    private var amountText: String {
        guard let quick = entry.quickCalories else {
            return entry.amount.displayText(basis: entry.snapshotBasis, sizes: entry.snapshotServingSizes)
        }
        return "\(quick.servings.formatted()) \(quick.servingNameForCount)"
    }

    private var content: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                if !hidesAmount {
                    Text(amountText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(entry.nutrients[.energy].map { energyUnit.format(kilocalories: $0) } ?? "—")
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Where Log Again put something, shown when the Log is on another day.
struct LogAgainConfirmation: Hashable {
    let id = UUID()
    let mealTypes: [MealType]

    /// "Added to today's Breakfast", or "… Breakfast and Snack".
    var message: String {
        var seen = Set<MealType>()
        let names = mealTypes.filter { seen.insert($0).inserted }.map(\.name)
        return String(localized: "Added to today’s \(names.formatted(.list(type: .and)))")
    }
}

/// What the Log's banner shows.
enum LogBanner: Hashable {
    case logAgain(LogAgainConfirmation)
    case deleted(LogDeletion)
}

/// Logged foods or a meal the Log just deleted, for the Undo banner.
struct LogDeletion: Hashable {
    var id = UUID()
    let message: String

    init(id: UUID = UUID(), message: String) {
        self.id = id
        self.message = message
    }

    /// "Deleted Banana", or "Deleted 2 Foods".
    init(names: [String]) {
        if names.count == 1, let name = names.first {
            self.init(message: String(localized: "Deleted \(name)"))
        } else {
            self.init(message: String(localized: "Deleted \(names.count) Foods"))
        }
    }

    /// "Deleted Breakfast".
    init(mealName: String) {
        self.init(message: String(localized: "Deleted \(mealName)"))
    }
}
