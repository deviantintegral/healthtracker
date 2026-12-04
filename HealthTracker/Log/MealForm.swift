import HealthCore
import HealthStore
import SwiftUI

/// Add or edit a meal. A new meal's type follows its time until the user
/// picks one.
struct MealForm: View {
    private let meal: Meal?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(\.dismiss) private var dismiss

    @State private var timestamp: Date
    @State private var mealType: MealType
    @State private var note: String
    @State private var typeChosen: Bool

    /// A new meal on `day`: now if it's today, otherwise noon.
    init(day: LoggedDay) {
        let timestamp = day == .today ? Date.now : day.start(in: .current).addingTimeInterval(12 * 3600)
        meal = nil
        _timestamp = State(initialValue: timestamp)
        _mealType = State(initialValue: MealType.default(forHour: Calendar.current.component(.hour, from: timestamp)))
        _note = State(initialValue: "")
        _typeChosen = State(initialValue: false)
    }

    init(meal: Meal) {
        self.meal = meal
        _timestamp = State(initialValue: meal.timestamp)
        _mealType = State(initialValue: meal.mealType)
        _note = State(initialValue: meal.note ?? "")
        _typeChosen = State(initialValue: true)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Time", selection: $timestamp)
                Picker("Meal", selection: typeSelection) {
                    ForEach(MealType.allCases) { Text($0.name).tag($0) }
                }
                TextField("Note", text: $note, axis: .vertical)
            }
            .formStyle(.grouped)
            .navigationTitle(meal == nil ? "New Meal" : "Edit Meal")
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
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 240)
        #endif
    }

    private var typeSelection: Binding<MealType> {
        Binding(get: { mealType }, set: { mealType = $0; typeChosen = true })
    }

    private func save() {
        let note = note.trimmed.isEmpty ? nil : note.trimmed
        modelContext.edit(undoManager: undoManager) {
            if let meal {
                // Bumps the entries' Health sync versions, since Health
                // stores the meal time on each entry's samples.
                meal.setTimestamp(timestamp)
                meal.mealType = mealType
                meal.note = note
            } else {
                modelContext.insert(Meal(timestamp: timestamp, timeZone: .current, mealType: mealType, note: note))
            }
        }
        dismiss()
    }
}
