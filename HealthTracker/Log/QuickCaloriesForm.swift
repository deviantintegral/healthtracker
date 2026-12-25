import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// What the Quick Calories fields hold while they're edited: the numbers in
/// the user's energy unit, as typed. `quickCalories(energyUnit:)` makes
/// HealthCore's `QuickCalories` from it (kJ converted to kcal), which owns
/// the validation and the total.
struct QuickCaloriesDraft: Equatable {
    var name = ""
    /// Per serving, in the user's energy unit.
    var energy: Double?
    var servings: Double? = 1
    /// Grams per serving.
    var protein: Double?
    var carbohydrate: Double?
    var fat: Double?
    /// Kept when editing an entry (Siri may have heard "slice"); the form
    /// doesn't offer it.
    var servingName = QuickCalories.defaultServingName
    /// The edited entry's energy, as shown and as stored: while the field
    /// still shows it, the stored kilocalories are kept, so a kJ round trip
    /// never rewrites the entry (and its Health sample) by a rounding error.
    private var editedEnergy: (shown: Double, kilocalories: Double)?

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.energy == rhs.energy && lhs.servings == rhs.servings
            && lhs.protein == rhs.protein && lhs.carbohydrate == rhs.carbohydrate && lhs.fat == rhs.fat
            && lhs.servingName == rhs.servingName
    }

    init(name: String = "") {
        self.name = name
    }

    /// The fields for editing `value`.
    init(_ value: QuickCalories, energyUnit: EnergyUnit) {
        name = value.name ?? ""
        let shown = energyUnit.value(fromKilocalories: value.energyKilocalories)
        energy = shown
        editedEnergy = (shown, value.energyKilocalories)
        servings = value.servings
        protein = value.proteinGrams
        carbohydrate = value.carbohydrateGrams
        fat = value.fatGrams
        servingName = value.servingName
    }

    /// The value the fields describe, or `nil` until it can be logged.
    func quickCalories(energyUnit: EnergyUnit) -> QuickCalories? {
        guard let energy, let servings else { return nil }
        let kilocalories = editedEnergy.flatMap { $0.shown == energy ? $0.kilocalories : nil }
            ?? energyUnit.kilocalories(from: energy)
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = QuickCalories(
            // A blank name is no name, as an entry reads back.
            name: trimmed.isEmpty ? nil : trimmed,
            energyKilocalories: kilocalories,
            servings: servings,
            servingName: servingName,
            proteinGrams: protein,
            carbohydrateGrams: carbohydrate,
            fatGrams: fat
        )
        return value.isValid ? value : nil
    }
}

/// The Quick Calories fields that can have focus, for editors that save in
/// place when focus moves.
enum QuickCaloriesField: Hashable {
    case name, energy, servings, protein, carbohydrate, fat
}

private extension View {
    /// Tracks the field's focus in `focus`, when an editor passed one.
    @ViewBuilder
    func tracksFocus(_ focus: FocusState<QuickCaloriesField?>.Binding?, as field: QuickCaloriesField) -> some View {
        if let focus {
            self.focused(focus, equals: field)
        } else {
            self
        }
    }
}

/// The Quick Calories fields, as `Form` sections: Name, Energy, Servings
/// (with a ½ stepper, as the amount screen has) and the optional macros,
/// then the total when there is more than one serving. Shared by the add
/// form and the editing form and inspector.
struct QuickCaloriesFields: View {
    @Binding var draft: QuickCaloriesDraft
    /// Called after the stepper changed the servings, for editors that save
    /// in place.
    var onStep: () -> Void = {}
    /// Tracks which field has focus, for editors that save in place.
    var focus: FocusState<QuickCaloriesField?>.Binding?

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        Section {
            LabeledContent("Name") {
                TextField("Name", text: $draft.name, prompt: Text("Quick Calories"))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    #if os(iOS)
                    .textInputAutocapitalization(.words)
                    #endif
                    .tracksFocus(focus, as: .name)
                    .accessibilityIdentifier("quick-calories-name")
            }
            field("Energy", value: $draft.energy, unit: energyUnit.rawValue, identifier: "quick-calories-energy", focus: .energy)
            LabeledContent("Servings") {
                HStack {
                    NumberField(title: "Servings", value: $draft.servings)
                            .tracksFocus(focus, as: .servings)
                        .accessibilityIdentifier("quick-calories-servings")
                    Stepper {
                        Text("Servings")
                    } onIncrement: {
                        step(up: true)
                    } onDecrement: {
                        step(up: false)
                    }
                    .labelsHidden()
                    .accessibilityValue(draft.servings.map { $0.formatted() } ?? "")
                    .accessibilityIdentifier("quick-calories-servings-stepper")
                }
            }
        } footer: {
            // The total is in the footer, not a row of its own: a row
            // inserted while a field has focus hung the app on iPad (see
            // `AmountFields`).
            VStack(alignment: .leading, spacing: 4) {
                Text("Energy is for one serving.")
                if let total {
                    Text("Total · \(energyUnit.format(kilocalories: total))")
                        .accessibilityIdentifier("quick-calories-total")
                }
            }
        }
        Section {
            macroField(.protein, value: $draft.protein, identifier: "quick-calories-protein", focus: .protein)
            macroField(.totalCarbohydrate, value: $draft.carbohydrate, identifier: "quick-calories-carbohydrate", focus: .carbohydrate)
            macroField(.totalFat, value: $draft.fat, identifier: "quick-calories-fat", focus: .fat)
        } header: {
            Text("Nutrients")
        } footer: {
            Text("Optional, for one serving.")
        }
    }

    /// The total energy, when there is more than one serving (or fewer).
    private var total: Double? {
        guard let servings = draft.servings, servings != 1,
              let value = draft.quickCalories(energyUnit: energyUnit)
        else { return nil }
        return value.totalKilocalories
    }

    private func field(_ label: LocalizedStringKey, value: Binding<Double?>, unit: String, identifier: String, focus field: QuickCaloriesField) -> some View {
        LabeledContent(label) {
            HStack {
                NumberField(title: label, value: value)
                    .tracksFocus(focus, as: field)
                    .accessibilityIdentifier(identifier)
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }

    private func macroField(_ nutrient: Nutrient, value: Binding<Double?>, identifier: String, focus: QuickCaloriesField) -> some View {
        field(LocalizedStringKey(nutrient.name), value: value, unit: nutrient.unit.symbol, identifier: identifier, focus: focus)
    }

    private func step(up: Bool) {
        draft.servings = AmountRules.halfStep(from: draft.servings, up: up)
        onStep()
    }
}

extension EntryDestination {
    /// The destination for a meal the Log shows, saved or not.
    init(_ meal: LogMeal) {
        switch meal {
        case .saved(let saved): self = .meal(saved)
        case .empty(let empty): self = .emptyMeal(empty)
        }
    }
}

/// Logs calories without a food: a name, the energy of one serving, how
/// many servings, and optionally protein, carbohydrate and fat. It pushes
/// inside Add Food's navigation stack, or sits in `QuickCaloriesSheet`.
/// Logging goes through `FoodEntry.logQuickCalories` in one undoable edit
/// ("Log Quick Calories"), which also inserts an empty destination meal.
///
/// In edit mode (`.edit`) the fields start from the entry and Save writes
/// them through `FoodEntry.setQuickCalories` in one undoable edit ("Change
/// Quick Calories"). The Mac and iPad inspector edits in place instead.
struct QuickCaloriesForm: View {
    enum Mode {
        case add(EntryDestination)
        case edit(FoodEntry)
    }

    private let mode: Mode
    private let undoManager: UndoManager?
    /// Called with the entry after it's logged, before the form dismisses.
    private let onLogged: (FoodEntry) -> Void
    /// Delete from Log, in edit mode only.
    private let onDelete: (() -> Void)?

    /// Where the meal's values come from when it has to be made: read once
    /// (the presenter re-creates this view, and a meal deleted meanwhile has
    /// no values left to read).
    private struct MealValues {
        var type: MealType
        /// `nil` for an empty meal, whose time follows the clock.
        var time: Date?
        var note: String?
    }

    /// - Parameters:
    ///   - loggedMeal: the meal an earlier log in the same Add Food dialog
    ///     made, so this one goes there too.
    ///   - onLogged: for the presenter's own bookkeeping; the form dismisses
    ///     itself afterwards.
    init(
        destination: EntryDestination,
        prefilledName: String? = nil,
        loggedMeal: PersistentIdentifier? = nil,
        undoManager: UndoManager?,
        onLogged: @escaping (FoodEntry) -> Void = { _ in }
    ) {
        mode = .add(destination)
        self.undoManager = undoManager
        onDelete = nil
        self.onLogged = onLogged
        self.loggedMeal = loggedMeal
        _draft = State(initialValue: QuickCaloriesDraft(name: prefilledName ?? ""))
        switch destination {
        case .meal(let meal):
            if meal.modelContext != nil, !meal.isDeleted {
                values = MealValues(type: meal.mealType, time: meal.timestamp, note: meal.note)
            }
        case .emptyMeal(let empty):
            values = MealValues(type: empty.mealType, time: nil, note: empty.note)
        }
    }

    /// Edits `entry`, a quick calories entry (`entry.isQuickCalories`).
    /// `onDelete` closes the form, then deletes the entry.
    init(entry: FoodEntry, undoManager: UndoManager?, onDelete: @escaping () -> Void) {
        mode = .edit(entry)
        self.undoManager = undoManager
        self.onDelete = onDelete
        onLogged = { _ in }
        loggedMeal = nil
        _draft = State(initialValue: entry.quickCalories.map { QuickCaloriesDraft($0, energyUnit: .current) } ?? QuickCaloriesDraft())
    }

    private let loggedMeal: PersistentIdentifier?
    private var values = MealValues(type: .snack)

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @State private var draft: QuickCaloriesDraft
    @State private var logFailed = false
    /// Save failed because the entry was deleted meanwhile.
    @State private var entryDeleted = false

    private var value: QuickCalories? { draft.quickCalories(energyUnit: energyUnit) }

    var body: some View {
        Form {
            QuickCaloriesFields(draft: $draft)
            if let onDelete {
                DeleteFromLogSection(action: onDelete)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Quick Calories")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(confirmTitle, action: confirm)
                    .disabled(value == nil)
                    .accessibilityIdentifier("quick-calories-log")
            }
        }
        .alert(failureTitle, isPresented: $logFailed) {
            Button("OK") {}
        } message: {
            Text("Try again.")
        }
        .deletedItemAlert(.loggedFood, isPresented: $entryDeleted)
    }

    private var confirmTitle: LocalizedStringKey {
        switch mode {
        case .add: "Log"
        case .edit: "Save"
        }
    }

    private var failureTitle: LocalizedStringKey {
        switch mode {
        case .add: "Couldn’t Log Quick Calories"
        case .edit: "Couldn’t Save Quick Calories"
        }
    }

    private func confirm() {
        guard let value else { return }
        switch mode {
        case .add(let destination): log(value, to: destination)
        case .edit(let entry): save(value, to: entry)
        }
    }

    private func save(_ value: QuickCalories, to entry: FoodEntry) {
        guard let entry = modelContext.liveModel(of: entry) else {
            entryDeleted = true
            return
        }
        // The form shows the entry as stored, so only a different value is
        // a change (and nothing is recorded for none).
        guard value != entry.quickCalories else {
            dismiss()
            return
        }
        let saved = modelContext.edit(undoManager: undoManager) { () -> Bool in
            (try? entry.setQuickCalories(value)) != nil
        }
        guard saved else {
            logFailed = true
            return
        }
        undoManager?.setActionName(String(localized: "Change Quick Calories"))
        dismiss()
    }

    private func log(_ value: QuickCalories, to destination: EntryDestination) {
        let entry = modelContext.edit(undoManager: undoManager) { () -> FoodEntry? in
            let meal = targetMeal(for: destination) ?? newMeal(for: destination)
            return try? FoodEntry.logQuickCalories(value, into: meal, in: modelContext)
        }
        guard let entry else {
            logFailed = true
            return
        }
        undoManager?.setActionName(String(localized: "Log Quick Calories"))
        onLogged(entry)
        dismiss()
    }

    /// The stored meal to log into, if there is one: the one an earlier log
    /// made, else the destination's own (or, for an empty meal, one saved
    /// meanwhile in another window).
    private func targetMeal(for destination: EntryDestination) -> Meal? {
        if let loggedMeal, let meal = modelContext.liveModel(loggedMeal, as: Meal.self) {
            return meal
        }
        switch destination {
        case .meal(let meal): return modelContext.liveModel(meal.persistentModelID, as: Meal.self)
        case .emptyMeal(let empty): return empty.savedMeal(in: modelContext)
        }
    }

    /// An empty meal's new meal, inserted with its first entry. Its time is
    /// the minute of the log today.
    private func newMeal(for destination: EntryDestination) -> Meal {
        let time: Date
        switch destination {
        case .meal: time = values.time ?? .now
        case .emptyMeal(let empty): time = empty.time()
        }
        let meal = Meal(timestamp: time, mealType: values.type, note: values.note)
        modelContext.insert(meal)
        return meal
    }
}

/// `QuickCaloriesForm` in edit mode, in its own sheet, with Cancel.
struct QuickCaloriesEditSheet: View {
    let entry: FoodEntry
    /// Closes the sheet, then deletes the entry.
    let onDelete: () -> Void

    @Environment(\.undoManager) private var undoManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            QuickCaloriesForm(entry: entry, undoManager: undoManager, onDelete: onDelete)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                            .accessibilityIdentifier("quick-calories-cancel")
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 380)
        #endif
    }
}

/// `QuickCaloriesForm` in its own sheet, with Cancel.
struct QuickCaloriesSheet: View {
    let destination: EntryDestination
    var prefilledName: String?
    let undoManager: UndoManager?
    var onLogged: (FoodEntry) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            QuickCaloriesForm(destination: destination, prefilledName: prefilledName, undoManager: undoManager, onLogged: onLogged)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                            .accessibilityIdentifier("quick-calories-cancel")
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 380)
        #endif
    }
}
