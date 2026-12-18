import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The inspector field an "open for editing" action (double-click,
/// Return, Edit Amount…, Edit Meal…) moves focus to.
enum LogInspectorField: Hashable {
    /// An entry's amount.
    case amount
    /// A meal's time.
    case mealTime
}

/// The selected entry in the Log's inspector: what was logged, its meal
/// and date and its amount, which save in place, and its nutrients.
struct EntryInspector: View {
    let entry: FoodEntry
    /// The Log window's undo manager, which records each change.
    let undoManager: UndoManager?
    /// The Log window's unsaved meals, which a move can fill.
    var unsavedMeals = UnsavedMeals()
    /// Called after a Meal or Date change moved the entry, with the day it
    /// is on now, so the Log can follow it there.
    var moved: (FoodEntry, LoggedDay) -> Void = { _, _ in }
    /// Set by an "open for editing" action; cleared once focus moves.
    @Binding var pendingFocus: LogInspectorField?
    /// Whether a field here has focus, so the Log leaves ⌘C and ⌘V to it.
    @Binding var isEditingText: Bool

    @Environment(\.modelContext) private var modelContext
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    @State private var choice: AmountUnit?
    @State private var quantity: Double?
    @FocusState private var amountFocused: Bool
    /// A quick calories entry shows these fields instead of the amount: the
    /// draft is what they hold, `quickBaseline` what was last shown or saved
    /// (a commit only acts on a change from it).
    @State private var quickDraft: QuickCaloriesDraft
    @State private var quickBaseline: QuickCaloriesDraft
    @FocusState private var quickFocus: QuickCaloriesField?
    /// The Meal and Date fields, mirroring the entry's meal: a change the
    /// user makes moves the entry (`moveIfChanged`).
    @State private var mealType: MealType
    @State private var date: Date
    @FocusState private var dateFocused: Bool

    init(
        entry: FoodEntry,
        undoManager: UndoManager?,
        pendingFocus: Binding<LogInspectorField?>,
        isEditingText: Binding<Bool>,
        unsavedMeals: UnsavedMeals = UnsavedMeals(),
        moved: @escaping (FoodEntry, LoggedDay) -> Void = { _, _ in }
    ) {
        self.entry = entry
        self.undoManager = undoManager
        self.unsavedMeals = unsavedMeals
        self.moved = moved
        _pendingFocus = pendingFocus
        _isEditingText = isEditingText
        _mealType = State(initialValue: entry.meal?.mealType ?? .snack)
        _date = State(initialValue: (entry.meal?.loggedDay ?? .today).start(in: .current))
        // Shown as stored, in the unit it was logged in.
        let (unit, shownQuantity) = AmountUnit.values(for: entry.amount)
        _choice = State(initialValue: unit)
        _quantity = State(initialValue: shownQuantity)
        let quick = entry.quickCalories.map { QuickCaloriesDraft($0, energyUnit: .current) } ?? QuickCaloriesDraft()
        _quickDraft = State(initialValue: quick)
        _quickBaseline = State(initialValue: quick)
    }

    private static func options(for entry: FoodEntry) -> AmountOptions {
        AmountOptions(basis: entry.snapshotBasis, servings: entry.snapshotServingSizes, labelNutrients: entry.labelNutrients, foodName: entry.name)
    }

    private var options: AmountOptions { Self.options(for: entry) }

    /// Whether the fields show the stored amount.
    private func showsStoredAmount(_ stored: EntryAmount) -> Bool {
        options.amount(choice, quantity) == stored
    }

    var body: some View {
        InspectorPane(title: entry.name, summary: entry.brand) {
            if let meal = entry.meal {
                Section {
                    // A change moves the food to that day's meal of that
                    // type (a saved one, else the window's unsaved one),
                    // or a new one (`FoodEntry.move(_:toDay:…)`). The time
                    // is the meal's: Edit Meal… changes it.
                    MealTypePicker(selection: $mealType, identifier: "inspector-entry-meal")
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                        .focused($dateFocused)
                        .accessibilityIdentifier("inspector-entry-date")
                    LabeledContent("Time", value: meal.timestamp.formatted(date: .omitted, time: .shortened))
                }
            }
            if entry.isQuickCalories {
                // Each field commits on submit or focus loss and the
                // stepper at once, as the amount does. The fields cover
                // the energy and macros, so there's no Nutrients section.
                QuickCaloriesFields(
                    draft: $quickDraft,
                    onStep: {
                        quickFocus = nil
                        commitQuickCalories()
                    },
                    focus: $quickFocus
                )
            } else {
                Section("Amount") {
                    AmountFields(
                        options: options,
                        choice: $choice,
                        quantity: $quantity,
                        amountIdentifier: "inspector-amount",
                        showsError: true,
                        // The Nutrients section below lists them.
                        showsMacros: false,
                        amountFocused: $amountFocused,
                        // A stepper tap saves at once and ends editing the
                        // field, so Edit > Undo (⌘Z) undoes the step rather
                        // than the field's typing.
                        onStep: {
                            amountFocused = false
                            commit()
                        }
                    )
                }
                Section("Nutrients") {
                    let nutrients = entry.nutrients
                    if nutrients.isEmpty {
                        Text("No nutrients recorded.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(nutrients.knownNutrients) { nutrient in
                            InspectorNutrientRow(
                                nutrient: nutrient,
                                amount: nutrients[nutrient] ?? 0,
                                incomplete: entry.incompleteNutrients.contains(nutrient),
                                energyUnit: energyUnit
                            )
                        }
                    }
                }
            }
        }
        // A unit pick or a stepper tap commits at once; the amount on
        // submit or focus loss.
        .onChange(of: choice) { commit() }
        .commitsOnSubmitOrFocusChange(amountFocused, perform: commit)
        .commitsOnSubmitOrFocusChange(quickFocus, perform: commitQuickCalories)
        .reportsEditing(amountFocused || quickFocus != nil || dateFocused, to: $isEditingText)
        // Undo, or another window, changed a quick entry: show it, unless
        // the user is typing.
        .onChange(of: entry.quickCalories) { _, value in
            guard quickFocus == nil, let value else { return }
            let shown = QuickCaloriesDraft(value, energyUnit: energyUnit)
            if quickDraft != shown { quickDraft = shown }
            quickBaseline = shown
        }
        // Undo, or another window, changed the amount: show it, unless the
        // user is typing a new one.
        .onChange(of: entry.amount) { _, amount in
            guard !amountFocused, !showsStoredAmount(amount) else { return }
            (choice, quantity) = AmountUnit.values(for: amount)
        }
        .focusesOnRequest($pendingFocus, for: .amount) {
            if entry.isQuickCalories {
                quickFocus = .energy
            } else {
                amountFocused = true
            }
        }
        // A meal pick moves the food at once. The date moves it on
        // Return or focus loss, or once it has stopped changing for a
        // second (the Mac's field changes with each digit or arrow press,
        // and each step would otherwise be a move), as Edit Meal's time.
        .onChange(of: mealType) { moveIfChanged() }
        .commitsOnSubmitOrFocusChange(dateFocused, perform: moveIfChanged)
        .task(id: date) {
            guard let meal = entry.meal, LoggedDay(date: date, timeZone: .current) != meal.loggedDay else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { moveIfChanged() }
        }
        // Undo, another window, Edit Meal… or sync changed where the entry
        // is (its meal, or that meal's type or day): show it, unless the
        // user is editing the date.
        .onChange(of: placement) { _, placement in
            guard let placement, !dateFocused else { return }
            if mealType != placement.type { mealType = placement.type }
            if LoggedDay(date: date, timeZone: .current) != placement.day { date = placement.day.start(in: .current) }
        }
    }

    /// Where the entry is logged, to notice changes made elsewhere.
    private struct Placement: Equatable {
        let meal: PersistentIdentifier
        let type: MealType
        let day: LoggedDay
    }

    private var placement: Placement? {
        guard let meal = entry.meal, !meal.isDeleted else { return nil }
        return Placement(meal: meal.persistentModelID, type: meal.mealType, day: meal.loggedDay)
    }

    /// Moves the entry to the fields' meal type and day, as one undoable
    /// change named "Move". Nothing happens when they match its meal
    /// already (including when they were just synced from it).
    private func moveIfChanged() {
        guard !entry.isDeleted, entry.modelContext != nil, let meal = entry.meal else { return }
        let day = LoggedDay(date: date, timeZone: .current)
        guard mealType != meal.mealType || day != meal.loggedDay else { return }
        let move = modelContext.edit(undoManager: undoManager) {
            unsavedMeals.move(entry, toDay: day, mealType: mealType, in: modelContext)
        }
        undoManager?.setActionName(String(localized: "Move"))
        if let filled = move.filled { unsavedMeals.filled(filled) }
        if let destination = move.meal { moved(entry, destination.loggedDay) }
    }

    /// Saves a valid, changed amount as one undoable change. Selecting an
    /// entry shows its stored amount, so it never rewrites it.
    private func commit() {
        guard !entry.isDeleted, entry.modelContext != nil,
              let amount = options.amount(choice, quantity), !showsStoredAmount(entry.amount)
        else { return }
        modelContext.edit(undoManager: undoManager) {
            try? entry.setAmount(amount)
        }
        undoManager?.setActionName(String(localized: "Change Amount"))
    }

    /// Saves a valid, changed quick calories draft as one undoable change
    /// named "Change Quick Calories". Showing the entry never rewrites it:
    /// only a change from what was last shown or saved does.
    private func commitQuickCalories() {
        guard entry.isQuickCalories, !entry.isDeleted, entry.modelContext != nil,
              quickDraft != quickBaseline,
              let value = quickDraft.quickCalories(energyUnit: energyUnit)
        else { return }
        let saved = modelContext.edit(undoManager: undoManager) {
            (try? entry.setQuickCalories(value)) != nil
        }
        guard saved else { return }
        undoManager?.setActionName(String(localized: "Change Quick Calories"))
        quickBaseline = quickDraft
    }
}

/// The selected meal in the Log's inspector: its time, type and note,
/// which save in place, with what it holds.
struct MealInspector: View {
    /// A stored meal, or one the Log shows but hasn't stored.
    enum Subject {
        case saved(Meal)
        case empty(EmptyMeal)
    }

    let subject: Subject
    /// The Log window's undo manager, which records each change to a
    /// stored meal.
    let undoManager: UndoManager?
    /// Applies new values to an empty meal (UI state only: nothing is
    /// stored until its first food).
    let updateEmptyMeal: (EmptyMeal, MealDraft) -> Void
    /// Called after a stored meal's time moves it to another day.
    let savedMealMoved: (Meal) -> Void
    @Binding var pendingFocus: LogInspectorField?
    @Binding var isEditingText: Bool

    @Environment(\.modelContext) private var modelContext
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    @State private var timestamp: Date
    @State private var mealType: MealType
    @State private var note: String
    /// The values last shown or saved: a commit only acts on a change from
    /// them. An empty meal on today follows the clock, so its time can't be
    /// compared with the meal's current one.
    @State private var baseline: MealDraft
    @FocusState private var focus: MealField?

    init(
        subject: Subject,
        undoManager: UndoManager?,
        updateEmptyMeal: @escaping (EmptyMeal, MealDraft) -> Void,
        savedMealMoved: @escaping (Meal) -> Void,
        pendingFocus: Binding<LogInspectorField?>,
        isEditingText: Binding<Bool>
    ) {
        self.subject = subject
        self.undoManager = undoManager
        self.updateEmptyMeal = updateEmptyMeal
        self.savedMealMoved = savedMealMoved
        _pendingFocus = pendingFocus
        _isEditingText = isEditingText
        let values = Self.values(of: subject)
        _timestamp = State(initialValue: values.timestamp)
        _mealType = State(initialValue: values.mealType)
        _note = State(initialValue: values.note ?? "")
        _baseline = State(initialValue: values)
    }

    var body: some View {
        InspectorPane(title: title, summary: summary) {
            Section {
                MealFields(
                    timestamp: $timestamp,
                    mealType: $mealType,
                    note: $note,
                    day: emptyMealDay,
                    focus: $focus,
                    identifierPrefix: "inspector-meal"
                )
            }
        }
        // A type pick commits at once; the time and note on submit or
        // focus loss.
        .onChange(of: mealType) { commit() }
        .commitsOnSubmitOrFocusChange(focus, perform: commit)
        // The date picker's popover on iPad and its stepper on the Mac
        // change the time without moving focus, so a time also commits
        // once it has stopped changing for a second.
        .task(id: timestamp) {
            guard timestamp != baseline.timestamp else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { commit() }
        }
        .reportsEditing(focus != nil, to: $isEditingText)
        // Undo, or another window, changed the stored meal: show it,
        // unless the user is editing a field.
        .onChange(of: storedValues) { _, values in
            guard focus == nil, let values else { return }
            show(values)
        }
        .focusesOnRequest($pendingFocus, for: .mealTime) { focus = .time }
    }

    private static func values(of subject: Subject) -> MealDraft {
        switch subject {
        case .saved(let meal): MealDraft(timestamp: meal.timestamp, mealType: meal.mealType, note: meal.note)
        case .empty(let meal): MealDraft(timestamp: meal.time(), mealType: meal.mealType, note: meal.note)
        }
    }

    /// The stored meal's values, to notice changes made elsewhere.
    private var storedValues: MealDraft? {
        guard case .saved(let meal) = subject, !meal.isDeleted else { return nil }
        return Self.values(of: subject)
    }

    /// An empty meal stays on its day.
    private var emptyMealDay: LoggedDay? {
        if case .empty(let meal) = subject { meal.day } else { nil }
    }

    /// The meal's type and time; only its type for an empty meal with no
    /// time the user set, as its header in the list (issue #312).
    private var title: String {
        if case .empty(let meal) = subject, meal.fixedTime == nil { return baseline.mealType.name }
        return "\(baseline.mealType.name) · \(baseline.timestamp.formatted(date: .omitted, time: .shortened))"
    }

    /// "3 foods · 450 kcal", or that nothing is logged yet.
    private var summary: String {
        guard case .saved(let meal) = subject else { return String(localized: "Nothing logged") }
        let count = meal.entries?.count ?? 0
        let energy = energyUnit.format(kilocalories: meal.nutrients[.energy] ?? 0)
        return count == 1
            ? String(localized: "1 food · \(energy)")
            : String(localized: "\(count) foods · \(energy)")
    }

    private func show(_ values: MealDraft) {
        timestamp = values.timestamp
        mealType = values.mealType
        note = values.note ?? ""
        baseline = values
    }

    /// Saves changed values: a stored meal as one undoable change named
    /// Edit Meal, an empty meal through the Log's state.
    private func commit() {
        let draft = MealDraft(timestamp: timestamp, mealType: mealType, note: note.trimmed.isEmpty ? nil : note.trimmed)
        guard draft != baseline else { return }
        switch subject {
        case .saved(let meal):
            guard !meal.isDeleted, meal.modelContext != nil else { return }
            let day = meal.loggedDay
            modelContext.edit(undoManager: undoManager) {
                if meal.timestamp != draft.timestamp {
                    // Bumps the entries' Health sync versions, since Health
                    // stores the meal time on each entry's samples.
                    meal.setTimestamp(draft.timestamp)
                }
                meal.mealType = draft.mealType
                meal.note = draft.note
            }
            undoManager?.setActionName(String(localized: "Edit Meal"))
            baseline = draft
            if meal.loggedDay != day { savedMealMoved(meal) }
        case .empty(let meal):
            var draft = draft
            if meal.followsClock, draft.timestamp == baseline.timestamp {
                // The time wasn't changed: keep the minute it shows now,
                // not the one it showed when selected.
                draft = MealDraft(timestamp: meal.time(), mealType: draft.mealType, note: draft.note)
                timestamp = draft.timestamp
            }
            baseline = draft
            updateEmptyMeal(meal, draft)
        }
    }
}

private extension View {
    /// Tells the Log whether a field here has focus, so the Log's Edit >
    /// Cut, Copy and Paste leave ⌘X, ⌘C and ⌘V to the field. Those
    /// commands are Mac-only, so iOS doesn't report it.
    func reportsEditing(_ isFocused: Bool, to isEditing: Binding<Bool>) -> some View {
        #if os(macOS)
        onChange(of: isFocused) { _, focused in isEditing.wrappedValue = focused }
            .onDisappear { isEditing.wrappedValue = false }
        #else
        self
        #endif
    }
}
