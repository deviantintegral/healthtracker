import HealthStore
import SwiftData
import SwiftUI

/// Add or edit a weight, entered in the display unit and stored in kg.
struct WeightForm: View {
    private let weight: WeightEntry?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.bodyWeightUnit) private var unit: BodyWeightUnit = .localeDefault

    @State private var timestamp: Date
    @State private var value: Double?
    @State private var note: String

    init(weight: WeightEntry? = nil) {
        self.weight = weight
        _timestamp = State(initialValue: weight?.timestamp ?? .now)
        _value = State(initialValue: weight.map { BodyWeightUnit.current.value(fromKilograms: $0.kilograms) })
        _note = State(initialValue: weight?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Weight") {
                    HStack {
                        NumberField(title: "Weight", value: $value, maximumFractionDigits: 1)
                            .accessibilityIdentifier("weight-value")
                        Text(unit.rawValue).foregroundStyle(.secondary)
                    }
                }
                DatePicker("Time", selection: $timestamp)
                TextField("Note", text: $note, axis: .vertical)
            }
            .formStyle(.grouped)
            .navigationTitle(weight == nil ? "New Weight Entry" : "Edit Weight")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled((value ?? 0) <= 0)
                        .accessibilityIdentifier("weight-save")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 240)
        #endif
    }

    private func save() {
        guard let value, value > 0 else { return }
        let kilograms = unit.kilograms(from: value)
        let note = note.trimmed.isEmpty ? nil : note.trimmed
        modelContext.edit(undoManager: undoManager) {
            if let weight {
                // Bumps the Health sync version, so Health gets the edit.
                // Health-origin weights never reach this form; `update`
                // refuses them anyway.
                try? weight.update(kilograms: kilograms, timestamp: timestamp, note: .some(note))
            } else {
                modelContext.insert(WeightEntry(timestamp: timestamp, kilograms: kilograms, note: note))
            }
        }
        dismiss()
    }
}
