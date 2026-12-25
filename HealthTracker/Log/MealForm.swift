import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Add or edit a meal. A new meal's type follows its time until the user
/// picks one.
///
/// A saved meal is edited in the store. A new meal, or an empty one in the
/// Log, isn't stored: Save hands the values back (`onSave`), and the meal
/// is saved with its first food. A new meal's Save goes straight on to Add
/// Food for it (the Log replaces this sheet), so its time and note aren't
/// left on an unsaved meal that a change of day drops.
struct MealForm: View {
    private enum Mode {
        case saved(Meal)
        case unsaved(isNew: Bool, day: LoggedDay, onSave: (MealDraft) -> Void)
    }

    private let mode: Mode
    /// The presenting window's undo manager, for edits to a saved meal. A
    /// sheet's own may not be its window's on macOS.
    private var undoManager: UndoManager?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var timestamp: Date
    @State private var mealType: MealType
    @State private var note: String
    @State private var typeChosen: Bool
    @State private var mealDeleted = false
    @FocusState private var focus: MealField?

    /// A new, unsaved meal on `day`: now if it's today, otherwise noon.
    init(day: LoggedDay, onSave: @escaping (MealDraft) -> Void) {
        let timestamp = day == .today ? Date.now : day.start(in: .current).addingTimeInterval(12 * 3600)
        mode = .unsaved(isNew: true, day: day, onSave: onSave)
        _timestamp = State(initialValue: timestamp)
        _mealType = State(initialValue: MealType.default(forHour: Calendar.current.component(.hour, from: timestamp)))
        _note = State(initialValue: "")
        _typeChosen = State(initialValue: false)
    }

    /// An empty meal in the Log, starting from the time it shows.
    init(emptyMeal: EmptyMeal, onSave: @escaping (MealDraft) -> Void) {
        mode = .unsaved(isNew: false, day: emptyMeal.day, onSave: onSave)
        _timestamp = State(initialValue: emptyMeal.time())
        _mealType = State(initialValue: emptyMeal.mealType)
        _note = State(initialValue: emptyMeal.note ?? "")
        _typeChosen = State(initialValue: true)
    }

    init(meal: Meal, undoManager: UndoManager?) {
        mode = .saved(meal)
        self.undoManager = undoManager
        _timestamp = State(initialValue: meal.timestamp)
        _mealType = State(initialValue: meal.mealType)
        _note = State(initialValue: meal.note ?? "")
        _typeChosen = State(initialValue: true)
    }

    var body: some View {
        NavigationStack {
            Form {
                MealFields(
                    timestamp: $timestamp,
                    mealType: typeSelection,
                    note: $note,
                    day: unsavedDay,
                    focus: $focus,
                    identifierPrefix: "meal"
                )
            }
            .formStyle(.grouped)
            .navigationTitle(title)
            .onChange(of: timestamp) { _, newValue in
                if !typeChosen {
                    mealType = MealType.default(forHour: Calendar.current.component(.hour, from: newValue))
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .accessibilityIdentifier("meal-save")
                }
            }
        }
        .deletedItemAlert(.meal, isPresented: $mealDeleted)
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 240)
        #endif
    }

    private var title: LocalizedStringKey {
        switch mode {
        case .unsaved(true, _, _): "New Meal"
        default: "Edit Meal"
        }
    }

    /// An unsaved meal stays on the day it's shown on: the Log keeps it
    /// only for that day.
    private var unsavedDay: LoggedDay? {
        if case .unsaved(_, let day, _) = mode { day } else { nil }
    }

    private var typeSelection: Binding<MealType> {
        Binding(get: { mealType }, set: { mealType = $0; typeChosen = true })
    }

    private func save() {
        let note = note.trimmed.isEmpty ? nil : note.trimmed
        switch mode {
        case .saved(let meal):
            guard let meal = modelContext.liveModel(of: meal) else {
                mealDeleted = true
                return
            }
            modelContext.edit(undoManager: undoManager) {
                // Bumps the entries' Health sync versions, since Health
                // stores the meal time on each entry's samples.
                meal.setTimestamp(timestamp)
                meal.mealType = mealType
                meal.note = note
            }
        case .unsaved(let isNew, _, let onSave):
            // Nothing is stored until the meal's first food is added, so
            // there is nothing to undo.
            onSave(MealDraft(timestamp: timestamp, mealType: mealType, note: note))
            // A new meal's `onSave` replaces this sheet with Add Food;
            // dismissing here would close that one.
            if isNew { return }
        }
        dismiss()
    }
}

/// A meal field that can have keyboard focus.
enum MealField: Hashable {
    case time
    case note
}

/// A meal's time, type and note, for a `Form`. Shared by the Meal sheet and
/// the Log inspector.
struct MealFields: View {
    @Binding var timestamp: Date
    @Binding var mealType: MealType
    @Binding var note: String
    /// Keeps the time on this day, for a meal that isn't stored yet: the
    /// Log keeps it only on its day, so the field shows only the time.
    var day: LoggedDay?
    var focus: FocusState<MealField?>.Binding
    /// Prefixes the fields' identifiers: "meal" gives "meal-time",
    /// "meal-type" and "meal-note".
    let identifierPrefix: String

    var body: some View {
        timePicker
            .focused(focus, equals: .time)
            .accessibilityIdentifier("\(identifierPrefix)-time")
        MealTypePicker(selection: $mealType, identifier: "\(identifierPrefix)-type")
        TextField("Note", text: $note, axis: .vertical)
            .focused(focus, equals: .note)
            .accessibilityIdentifier("\(identifierPrefix)-note")
    }

    @ViewBuilder
    private var timePicker: some View {
        if let day {
            let start = day.start(in: .current)
            let end = day.adding(days: 1).start(in: .current).addingTimeInterval(-60)
            DatePicker("Time", selection: $timestamp, in: start...end, displayedComponents: .hourAndMinute)
        } else {
            DatePicker("Time", selection: $timestamp)
        }
    }
}

/// The Meal picker: the four meal types. The Meal form's, and the
/// logged-food editor's (sheet and inspector), where a change moves the
/// food.
struct MealTypePicker: View {
    @Binding var selection: MealType
    let identifier: String

    var body: some View {
        Picker("Meal", selection: $selection) {
            ForEach(MealType.allCases) { Text($0.name).tag($0) }
        }
        .accessibilityIdentifier(identifier)
    }
}
