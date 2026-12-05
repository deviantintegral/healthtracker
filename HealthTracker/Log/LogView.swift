import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Meals for one day, with day navigation.
struct LogView: View {
    @Binding var newItem: NewItem?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    @State private var day = LoggedDay.today
    /// Today as of the last day change, to tell whether `day` was showing
    /// today when the date moved on.
    @State private var lastToday = LoggedDay.today
    @State private var sheet: LogSheet?
    /// Selected entry rows (macOS). Meal headers aren't selectable.
    @State private var selection = Set<PersistentIdentifier>()
    @State private var confirmation: LogAgainConfirmation?
    /// Unsaved meals added with + or changed with Edit Meal…, for `day`.
    /// UI state only: a meal is stored with its first food, and these are
    /// dropped when the day changes or the window closes.
    @State private var addedMeals: [EmptyMeal] = []

    var body: some View {
        DayMealsList(
            day: day,
            addedMeals: addedMeals.filter { $0.day == day },
            selection: $selection,
            actions: actions
        )
            .safeAreaInset(edge: .top, spacing: 0) {
                DayNavigationBar(day: $day)
                    .background(.bar)
            }
            .overlay(alignment: .bottom) {
                if let confirmation {
                    // Stays until the user acts: Show Today, Dismiss, or
                    // moving to another day. It has a button, so it doesn't
                    // time out: someone using VoiceOver or Switch Control
                    // can take longer than any fixed time to reach it.
                    LogAgainBanner(confirmation: confirmation) {
                        day = .today
                        self.confirmation = nil
                    } dismiss: {
                        self.confirmation = nil
                    }
                    .padding()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.default, value: confirmation)
            .navigationTitle(AppSection.log.title)
            #if os(iOS)
            // A large title scrolls under the day-navigation inset and is
            // hidden by it, so Log uses the inline title.
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Paste Meal", systemImage: "doc.on.clipboard", action: paste)
                        .disabled(copiedMeal == nil)
                        .help("Paste the copied meal onto this day")
                        .accessibilityIdentifier("log-paste-meal")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("New Meal", systemImage: "plus") { sheet = .newMeal }
                        .accessibilityIdentifier("add-meal")
                }
            }
            .focusedSceneValue(\.logDay, $day)
            .focusedSceneValue(\.logSelectionActions, selectionActions)
            // Withheld while a sheet is open, so ⌘C and ⌘V in its text
            // fields stay with the system's Copy and Paste.
            .focusedSceneValue(\.mealPasteboard, sheet == nil ? mealPasteboard : nil)
            .focusedFavoriteTarget(selectedFoods, context: modelContext, undoManager: undoManager)
            .onChange(of: day) {
                selection.removeAll()
                addedMeals.removeAll()
                confirmation = nil
            }
            // The only sheet on this screen: meal sections ask for theirs
            // through `present`, because nested sheet modifiers don't
            // reliably present on macOS.
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .newMeal:
                    MealForm(day: day) { [day] draft in addedMeals.append(.added(draft, on: day)) }
                case .addEntry(let meal): EntryForm(meal: meal, undoManager: undoManager)
                case .editMeal(let meal): MealForm(meal: meal, undoManager: undoManager)
                case .editEntry(let entry): EntryAmountEditor(entry: entry)
                case .addToEmptyMeal(let meal):
                    // Once saved, the meal fills its type's slot itself.
                    EntryForm(emptyMeal: meal, undoManager: undoManager) { addedMeals.removeAll { $0.id == meal.id } }
                case .editEmptyMeal(let meal):
                    MealForm(emptyMeal: meal) { draft in update(meal, with: draft) }
                }
            }
            .onNewItem(.meal, request: $newItem) { sheet = .newMeal }
            // A meal reminder: Add Food for today's meal of its type, or
            // for a new one. Like `onNewItem`, it also runs on appear and
            // replaces any open sheet.
            .task(id: newItem) {
                guard case .addFood(let type) = newItem else { return }
                newItem = nil
                day = .today
                if let meal = try? Meal.todaysMeal(ofType: type, in: modelContext) {
                    sheet = .addEntry(meal)
                } else {
                    // The day's empty meal for that type: saved with its
                    // first food, so cancelling leaves no empty meal.
                    sheet = .addToEmptyMeal(.slot(type, on: .today))
                }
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

    // MARK: Actions

    private var actions: LogActions {
        LogActions(
            present: { sheet = $0 },
            logAgain: logAgain,
            logMealAgain: logMealAgain,
            copy: { MealClipboard.shared.mealID = $0.persistentModelID },
            delete: delete
        )
    }

    /// The copied meal, if it still exists.
    private var copiedMeal: Meal? {
        MealClipboard.shared.mealID.flatMap { Meal.withID($0, in: modelContext) }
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
        self.confirmation = confirmation
        AccessibilityNotification.Announcement(confirmation.message).post()
    }

    private func paste() {
        guard let meal = copiedMeal else { return }
        modelContext.edit(undoManager: undoManager) {
            _ = meal.paste(onto: day, in: modelContext)
        }
        undoManager?.setActionName(String(localized: "Paste Meal"))
    }

    /// Edit Meal… on an empty meal. The day's empty meal for a type becomes
    /// an added one with the form's time, which then stays fixed.
    private func update(_ meal: EmptyMeal, with draft: MealDraft) {
        let updated = EmptyMeal.added(draft, on: meal.day, replacing: meal.id)
        if let index = addedMeals.firstIndex(where: { $0.id == meal.id }) {
            addedMeals[index] = updated
        } else {
            addedMeals.append(updated)
        }
    }

    private func delete(_ entries: [FoodEntry]) {
        // Through HealthRecords, so each entry's Health samples are deleted
        // too.
        modelContext.edit(undoManager: undoManager) {
            for entry in entries {
                HealthRecords.delete(entry, in: modelContext)
            }
        }
        selection.subtract(entries.map(\.persistentModelID))
    }

    // MARK: Selection (macOS)

    private var selectedEntries: [FoodEntry] {
        selection
            .compactMap { modelContext.model(for: $0) as? FoodEntry }
            .filter { $0.modelContext != nil && $0.meal != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var selectedFoods: [Food] {
        var seen = Set<PersistentIdentifier>()
        return selectedEntries.compactMap(\.food).filter { seen.insert($0.persistentModelID).inserted }
    }

    /// The meal containing the selection, if it is all in one meal.
    private var selectedMeal: Meal? {
        let meals = selectedEntries.compactMap(\.meal)
        guard let first = meals.first, meals.allSatisfy({ $0 === first }) else { return nil }
        return first
    }

    private var selectionActions: LogSelectionActions? {
        let entries = selectedEntries
        guard !entries.isEmpty else { return nil }
        var logMealAgain: (() -> Void)?
        if let meal = selectedMeal, meal.canLogAgain() {
            logMealAgain = { self.logMealAgain(meal) }
        }
        return LogSelectionActions(logAgain: { logAgain(entries) }, logMealAgain: logMealAgain)
    }

    /// Edit > Copy Meal and Paste Meal (⌘C, ⌘V) for the focused window.
    private var mealPasteboard: MealPasteboardActions {
        var copy: (() -> Void)?
        if let meal = selectedMeal {
            copy = { MealClipboard.shared.mealID = meal.persistentModelID }
        }
        return MealPasteboardActions(copy: copy, paste: copiedMeal == nil ? nil : { paste() })
    }
}

/// What the Log's rows and headers can do, handed down from `LogView`.
private struct LogActions {
    let present: (LogSheet) -> Void
    let logAgain: ([FoodEntry]) -> Void
    let logMealAgain: (Meal) -> Void
    let copy: (Meal) -> Void
    let delete: ([FoodEntry]) -> Void
}

/// A form the Log screen can show.
private enum LogSheet: Identifiable {
    case newMeal
    case addEntry(Meal)
    case editMeal(Meal)
    case editEntry(FoodEntry)
    case addToEmptyMeal(EmptyMeal)
    case editEmptyMeal(EmptyMeal)

    enum ID: Hashable {
        case newMeal
        case addEntry(PersistentIdentifier)
        case editMeal(PersistentIdentifier)
        case editEntry(PersistentIdentifier)
        case addToEmptyMeal(EmptyMeal.ID)
        case editEmptyMeal(EmptyMeal.ID)
    }

    var id: ID {
        switch self {
        case .newMeal: .newMeal
        case .addEntry(let meal): .addEntry(meal.persistentModelID)
        case .editMeal(let meal): .editMeal(meal.persistentModelID)
        case .editEntry(let entry): .editEntry(entry.persistentModelID)
        case .addToEmptyMeal(let meal): .addToEmptyMeal(meal.id)
        case .editEmptyMeal(let meal): .editEmptyMeal(meal.id)
        }
    }
}

/// A meal in the Log: saved, or empty and not stored yet.
private enum LogMeal: Identifiable {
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
}

private struct DayMealsList: View {
    let day: LoggedDay
    /// Unsaved meals added with + for this day.
    let addedMeals: [EmptyMeal]
    @Binding var selection: Set<PersistentIdentifier>
    let actions: LogActions
    @Query private var candidates: [Meal]
    @Environment(\.modelContext) private var modelContext

    init(day: LoggedDay, addedMeals: [EmptyMeal], selection: Binding<Set<PersistentIdentifier>>, actions: LogActions) {
        self.day = day
        self.addedMeals = addedMeals
        _selection = selection
        self.actions = actions
        _candidates = Query(Meal.candidates(for: day))
    }

    /// Saved meals, added meals, and an empty meal for each type the day
    /// has neither of; grouped by meal type, then in time order.
    ///
    /// Only the empty meals for missing types follow the clock, and none
    /// shares a type with another meal, so the order doesn't change as the
    /// minutes pass.
    private var meals: [LogMeal] {
        let saved = candidates.filter { $0.loggedDay == day }
        let slots = EmptyMeals.missingTypes(saved: saved.map(\.mealType), unsaved: addedMeals.map(\.mealType))
            .map { EmptyMeal.slot($0, on: day) }
        let all = saved.map(LogMeal.saved) + (addedMeals + slots).map(LogMeal.empty)
        let order = Dictionary(uniqueKeysWithValues: MealType.allCases.enumerated().map { ($1, $0) })
        return all.sorted { (order[$0.mealType]!, $0.time) < (order[$1.mealType]!, $1.time) }
    }

    @ViewBuilder
    private func section(_ meal: LogMeal) -> some View {
        switch meal {
        case .saved(let meal): MealSection(meal: meal, actions: actions)
        case .empty(let meal): EmptyMealSection(meal: meal, actions: actions)
        }
    }

    var body: some View {
        list
    }

    #if os(macOS)
    private var list: some View {
        List(selection: $selection) {
            ForEach(meals) { meal in
                section(meal)
            }
        }
        .contextMenu(forSelectionType: PersistentIdentifier.self) { ids in
            let chosen = entries(for: ids)
            if !chosen.isEmpty {
                Button("Edit Amount…") { actions.present(.editEntry(chosen[0])) }
                    .disabled(chosen.count != 1)
                Button("Log Again Today") { actions.logAgain(chosen) }
                Divider()
                Button("Delete", role: .destructive) { actions.delete(chosen) }
            }
        } primaryAction: { ids in
            if let entry = entries(for: ids).first { actions.present(.editEntry(entry)) }
        }
        .onDeleteCommand { actions.delete(entries(for: selection)) }
    }

    private func entries(for ids: Set<PersistentIdentifier>) -> [FoodEntry] {
        ids.compactMap { modelContext.model(for: $0) as? FoodEntry }
            .filter { $0.modelContext != nil }
            .sorted { $0.createdAt < $1.createdAt }
    }
    #else
    private var list: some View {
        List {
            ForEach(meals) { meal in
                section(meal)
            }
        }
    }
    #endif
}

private struct MealSection: View {
    let meal: Meal
    let actions: LogActions

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    @State private var confirmingDelete = false

    var body: some View {
        Section {
            ForEach(meal.sortedEntries) { entry in
                entryRow(entry)
            }
            .onDelete { offsets in
                let entries = meal.sortedEntries
                actions.delete(offsets.map { entries[$0] })
            }
            Button("Add Food", systemImage: "plus") { actions.present(.addEntry(meal)) }
                .accessibilityIdentifier("add-entry")
        } header: {
            HStack {
                Text("\(meal.mealType.name) · \(meal.timestamp.formatted(date: .omitted, time: .shortened))")
                    .accessibilityIdentifier("meal-header")
                Spacer()
                Text(energyUnit.format(kilocalories: meal.nutrients[.energy] ?? 0))
                Menu("Meal Actions", systemImage: "ellipsis.circle") {
                    Button("Edit Meal…") { actions.present(.editMeal(meal)) }
                    if meal.canLogAgain() {
                        Button("Log Meal Again Today", systemImage: "arrow.uturn.forward") { actions.logMealAgain(meal) }
                            .accessibilityIdentifier("meal-log-again")
                    }
                    Button("Copy Meal", systemImage: "doc.on.doc") { actions.copy(meal) }
                        .accessibilityIdentifier("meal-copy")
                    Divider()
                    Button("Delete Meal…", role: .destructive) { confirmingDelete = true }
                }
                .labelStyle(.iconOnly)
                .fixedSize()
                .accessibilityIdentifier("meal-actions-\(meal.mealType.name)")
            }
        }
        .confirmationDialog("Delete this meal and its foods?", isPresented: $confirmingDelete) {
            Button("Delete Meal", role: .destructive) {
                // Through HealthRecords, so each entry's Health samples are
                // deleted too.
                modelContext.edit(undoManager: undoManager) { HealthRecords.delete(meal, in: modelContext) }
            }
        }
    }

    @ViewBuilder
    private func entryRow(_ entry: FoodEntry) -> some View {
        #if os(macOS)
        // Selectable; the list's context menu and double-click act on the
        // selection.
        EntryRow(entry: entry, energyUnit: energyUnit)
            .accessibilityIdentifier("entry-row-\(entry.name)")
            .siriEntity(entry)
            .tag(entry.persistentModelID)
        #else
        Button {
            actions.present(.editEntry(entry))
        } label: {
            EntryRow(entry: entry, energyUnit: energyUnit)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("entry-row-\(entry.name)")
        .siriEntity(entry)
        .contextMenu {
            Button("Edit Amount…") { actions.present(.editEntry(entry)) }
            Button("Log Again Today", systemImage: "arrow.uturn.forward") { actions.logAgain([entry]) }
                .accessibilityIdentifier("entry-log-again")
            Button("Delete", role: .destructive) { actions.delete([entry]) }
        }
        #endif
    }
}

/// An empty meal: Add Food saves it with its first food. It has no
/// entries to select, copy, log again or delete, so its menu has only Edit
/// Meal….
private struct EmptyMealSection: View {
    let meal: EmptyMeal
    let actions: LogActions

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        Section {
            Button("Add Food", systemImage: "plus") { actions.present(.addToEmptyMeal(meal)) }
                .accessibilityIdentifier("empty-meal-add-\(meal.mealType.name)")
        } header: {
            HStack {
                if meal.followsClock {
                    // Today's empty meals show the current minute.
                    TimelineView(.everyMinute) { context in
                        title(at: context.date)
                    }
                } else {
                    title(at: .now)
                }
                Spacer()
                Text(energyUnit.format(kilocalories: 0))
                    // The title already says nothing is logged.
                    .accessibilityHidden(true)
                Menu("Meal Actions", systemImage: "ellipsis.circle") {
                    Button("Edit Meal…") { actions.present(.editEmptyMeal(meal)) }
                }
                .labelStyle(.iconOnly)
                .fixedSize()
                .accessibilityIdentifier("empty-meal-actions-\(meal.mealType.name)")
            }
        }
    }

    private func title(at now: Date) -> some View {
        let time = meal.time(now: now).formatted(date: .omitted, time: .shortened)
        return Text("\(meal.mealType.name) · \(time)")
            .accessibilityLabel("\(meal.mealType.name), nothing logged, \(time)")
            .accessibilityIdentifier("empty-meal-\(meal.mealType.name)")
    }
}

private struct EntryRow: View {
    let entry: FoodEntry
    let energyUnit: EnergyUnit

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                Text(entry.amount.displayText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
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
        return String(localized: "Added to today's \(names.formatted(.list(type: .and)))")
    }
}

/// A short confirmation at the bottom of the Log with Show Today and
/// Dismiss buttons.
private struct LogAgainBanner: View {
    let confirmation: LogAgainConfirmation
    let showToday: () -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Label(confirmation.message, systemImage: "checkmark.circle.fill")
                .accessibilityIdentifier("log-again-confirmation")
            Button("Show Today", action: showToday)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("log-again-show-today")
            Button("Dismiss", systemImage: "xmark", action: dismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Dismiss")
                .accessibilityIdentifier("log-again-dismiss")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: .capsule)
        .shadow(radius: 4, y: 2)
        .accessibilityElement(children: .contain)
    }
}
