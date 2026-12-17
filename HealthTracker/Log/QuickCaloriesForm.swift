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

    init(name: String = "") {
        self.name = name
    }

    /// The fields for editing `value`.
    init(_ value: QuickCalories, energyUnit: EnergyUnit) {
        name = value.name ?? ""
        energy = energyUnit.value(fromKilocalories: value.energyKilocalories)
        servings = value.servings
        protein = value.proteinGrams
        carbohydrate = value.carbohydrateGrams
        fat = value.fatGrams
        servingName = value.servingName
    }

    /// The value the fields describe, or `nil` until it can be logged.
    func quickCalories(energyUnit: EnergyUnit) -> QuickCalories? {
        guard let energy, let servings else { return nil }
        let value = QuickCalories(
            name: name,
            energyKilocalories: energyUnit.kilocalories(from: energy),
            servings: servings,
            servingName: servingName,
            proteinGrams: protein,
            carbohydrateGrams: carbohydrate,
            fatGrams: fat
        )
        return value.isValid ? value : nil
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
                    .accessibilityIdentifier("quick-calories-name")
            }
            field("Energy", value: $draft.energy, unit: energyUnit.rawValue, identifier: "quick-calories-energy")
            LabeledContent("Servings") {
                HStack {
                    NumberField(title: "Servings", value: $draft.servings)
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
            macroField(.protein, value: $draft.protein, identifier: "quick-calories-protein")
            macroField(.totalCarbohydrate, value: $draft.carbohydrate, identifier: "quick-calories-carbohydrate")
            macroField(.totalFat, value: $draft.fat, identifier: "quick-calories-fat")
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

    private func field(_ label: LocalizedStringKey, value: Binding<Double?>, unit: String, identifier: String) -> some View {
        LabeledContent(label) {
            HStack {
                NumberField(title: label, value: value)
                    .accessibilityIdentifier(identifier)
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }

    private func macroField(_ nutrient: Nutrient, value: Binding<Double?>, identifier: String) -> some View {
        field(LocalizedStringKey(nutrient.name), value: value, unit: nutrient.unit.symbol, identifier: identifier)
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
/// Editing an entry (a later task) adds a `.edit(FoodEntry)` mode: the
/// fields are `QuickCaloriesFields`, the draft `QuickCaloriesDraft`, and
/// only `confirm` and the confirm title differ.
struct QuickCaloriesForm: View {
    enum Mode {
        case add(EntryDestination)
    }

    private let mode: Mode
    private let undoManager: UndoManager?
    /// Called with the entry after it's logged, before the form dismisses.
    private let onLogged: (FoodEntry) -> Void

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

    private let loggedMeal: PersistentIdentifier?
    private var values = MealValues(type: .snack)

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @State private var draft: QuickCaloriesDraft
    @State private var logFailed = false

    private var value: QuickCalories? { draft.quickCalories(energyUnit: energyUnit) }

    var body: some View {
        Form {
            QuickCaloriesFields(draft: $draft)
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
        .alert("Couldn’t Log Quick Calories", isPresented: $logFailed) {
            Button("OK") {}
        } message: {
            Text("Try again.")
        }
    }

    private var confirmTitle: LocalizedStringKey {
        switch mode {
        case .add: "Log"
        }
    }

    private func confirm() {
        guard let value else { return }
        switch mode {
        case .add(let destination): log(value, to: destination)
        }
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
