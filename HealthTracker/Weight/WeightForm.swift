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
    /// The latest weight, the field's placeholder for a new weight.
    @State private var placeholder: String?
    @FocusState private var valueFocused: Bool
    @State private var weightDeleted = false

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
                        NumberField(
                            title: "Weight", value: $value, maximumFractionDigits: 1,
                            prompt: placeholder.map { Text(verbatim: $0) }
                        )
                        .focused($valueFocused)
                        .accessibilityIdentifier("weight-value")
                        Text(unit.rawValue).foregroundStyle(.secondary)
                    }
                }
                DatePicker("Date", selection: $timestamp)
                TextField("Note", text: $note, axis: .vertical)
            }
            .formStyle(.grouped)
            .numberFieldForm()
            .navigationTitle(weight == nil ? "Log Weight" : "Edit Weight")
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
        .deletedItemAlert(.weight, isPresented: $weightDeleted)
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 240)
        #endif
        .task {
            // A new weight: the keyboard comes up at once (and the Mac's
            // field takes focus), from the button, File menu, empty state
            // or a reminder. The last weight is the placeholder, not a
            // prefill, so an untouched field still can't be saved.
            // Editing leaves focus alone.
            guard weight == nil else { return }
            placeholder = latestWeightText()
            valueFocused = true
        }
    }

    private func latestWeightText() -> String? {
        var descriptor = WeightEntry.newestFirst
        descriptor.fetchLimit = 1
        guard let latest = try? modelContext.fetch(descriptor).first else { return nil }
        let value = unit.value(fromKilograms: latest.kilograms)
        return value.formatted(.number.precision(.fractionLength(1)).grouping(.never))
    }

    private func save() {
        guard let value, value > 0 else { return }
        let kilograms = unit.kilograms(from: value)
        let note = note.trimmed.isEmpty ? nil : note.trimmed
        let existing = weight.flatMap { modelContext.liveModel(of: $0) }
        guard weight == nil || existing != nil else {
            weightDeleted = true
            return
        }
        modelContext.edit(undoManager: undoManager) {
            if let existing {
                // Bumps the Health sync version, so Health gets the edit.
                // Health-origin weights never reach this form; `update`
                // refuses them anyway.
                try? existing.update(kilograms: kilograms, timestamp: timestamp, note: .some(note))
            } else {
                modelContext.insert(WeightEntry(timestamp: timestamp, kilograms: kilograms, note: note))
            }
        }
        dismiss()
    }
}
