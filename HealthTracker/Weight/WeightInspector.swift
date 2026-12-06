import HealthStore
import SwiftData
import SwiftUI

/// The inspector field an "open for editing" action (double-click,
/// Return, Edit…) moves focus to.
enum WeightInspectorField: Hashable {
    case value
}

/// The selected weight in the Weight section's inspector. An app-origin
/// weight is edited in place; a Health-origin weight is shown read-only,
/// as HealthKit only lets the app change its own samples.
struct WeightInspector: View {
    let weight: WeightEntry
    /// The Weight section's undo manager, which records each change.
    let undoManager: UndoManager?
    /// Set by an "open for editing" action; cleared once focus moves.
    @Binding var pendingFocus: WeightInspectorField?

    var body: some View {
        if weight.origin == .health {
            HealthWeightPane(weight: weight)
        } else {
            WeightEditor(weight: weight, undoManager: undoManager, pendingFocus: $pendingFocus)
        }
    }
}

/// A weight imported from Health: its values and source, with where to
/// change it.
private struct HealthWeightPane: View {
    let weight: WeightEntry

    @AppStorage(PreferenceKey.bodyWeightUnit) private var unit: BodyWeightUnit = .localeDefault

    private var source: String {
        weight.healthSourceName ?? String(localized: "Apple Health")
    }

    var body: some View {
        InspectorPane(title: unit.format(kilograms: weight.kilograms), summary: String(localized: "From \(source)")) {
            Section {
                LabeledContent("Weight", value: unit.format(kilograms: weight.kilograms))
                LabeledContent("Time", value: weight.timestamp.formatted(date: .abbreviated, time: .shortened))
                if let note = weight.note, !note.isEmpty {
                    LabeledContent("Note", value: note)
                }
                LabeledContent("Source", value: source)
                    .accessibilityIdentifier("inspector-weight-source")
            }
            Section {
                Text(explanation)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("inspector-weight-readonly")
            }
        }
    }

    private var explanation: String {
        #if os(iOS)
        String(localized: "To change or delete this weight, use the Health app.")
        #else
        String(localized: "This weight came from Apple Health on your iPhone. To change or delete it, use the Health app there.")
        #endif
    }
}

/// An app-origin weight's value, time and note, which save in place.
private struct WeightEditor: View {
    /// What the fields hold, in the display unit.
    struct Draft: Equatable {
        var value: Double
        var timestamp: Date
        /// Trimmed; empty for no note.
        var note: String
    }

    private enum Field: Hashable {
        case value
        case note
    }

    let weight: WeightEntry
    let undoManager: UndoManager?
    @Binding var pendingFocus: WeightInspectorField?

    @Environment(\.modelContext) private var modelContext
    @AppStorage(PreferenceKey.bodyWeightUnit) private var unit: BodyWeightUnit = .localeDefault

    @State private var value: Double?
    @State private var timestamp: Date
    @State private var note: String
    /// The values last shown or saved: a commit only acts on a change from
    /// them, so an untouched field never commits.
    @State private var baseline: Draft
    @FocusState private var focus: Field?

    init(weight: WeightEntry, undoManager: UndoManager?, pendingFocus: Binding<WeightInspectorField?>) {
        self.weight = weight
        self.undoManager = undoManager
        _pendingFocus = pendingFocus
        let draft = Self.draft(of: weight, unit: BodyWeightUnit.current)
        _value = State(initialValue: draft.value)
        _timestamp = State(initialValue: draft.timestamp)
        _note = State(initialValue: draft.note)
        _baseline = State(initialValue: draft)
    }

    var body: some View {
        InspectorPane(
            title: unit.format(kilograms: unit.kilograms(from: baseline.value)),
            summary: baseline.timestamp.formatted(date: .abbreviated, time: .shortened)
        ) {
            Section {
                LabeledContent {
                    HStack {
                        NumberField(title: "Weight", value: $value, maximumFractionDigits: 1)
                            .focused($focus, equals: .value)
                            .accessibilityIdentifier("inspector-weight-value")
                        Text(unit.rawValue).foregroundStyle(.secondary)
                    }
                } label: {
                    Text("Weight")
                    // In the field's row rather than a row of its own: on
                    // iPad, inserting a form row while a field had focus
                    // hung the app.
                    if (value ?? 0) <= 0 {
                        Label("Enter a weight above zero.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("inspector-weight-value-error")
                    }
                }
                DatePicker("Time", selection: $timestamp)
                    .accessibilityIdentifier("inspector-weight-time")
                TextField("Note", text: $note, axis: .vertical)
                    .focused($focus, equals: .note)
                    .accessibilityIdentifier("inspector-weight-note")
            }
        }
        .commitsOnSubmitOrFocusChange(focus, perform: commit)
        // The date picker's popover on iPad and its stepper on the Mac
        // change the time without moving focus, so a time also commits
        // once it has stopped changing for a second.
        .task(id: timestamp) {
            guard timestamp != baseline.timestamp else { return }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { commit() }
        }
        // Undo, or another window, changed the weight: show it, unless the
        // user is editing a field.
        .onChange(of: storedValues) { _, values in
            guard focus == nil, let values else { return }
            show(values)
        }
        // The unit changed (in Settings): show the same weight in it.
        .onChange(of: unit) {
            guard !weight.isDeleted, weight.modelContext != nil else { return }
            show(Self.draft(of: weight, unit: unit))
        }
        .focusesOnRequest($pendingFocus, for: .value) { focus = .value }
    }

    /// The weight's values as the fields show them: the weight rounded as
    /// `WeightForm` displays it.
    private static func draft(of weight: WeightEntry, unit: BodyWeightUnit) -> Draft {
        Draft(
            value: rounded(unit.value(fromKilograms: weight.kilograms)),
            timestamp: weight.timestamp,
            note: weight.note?.trimmed ?? ""
        )
    }

    private static func rounded(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    /// The stored weight's values, to notice changes made elsewhere.
    private var storedValues: Draft? {
        guard !weight.isDeleted, weight.modelContext != nil else { return nil }
        return Self.draft(of: weight, unit: unit)
    }

    private func show(_ draft: Draft) {
        value = draft.value
        timestamp = draft.timestamp
        note = draft.note
        baseline = draft
    }

    /// Saves a valid, changed weight as one undoable change.
    private func commit() {
        guard !weight.isDeleted, weight.modelContext != nil, weight.origin != .health,
              let value, value > 0
        else { return }
        let draft = Draft(value: Self.rounded(value), timestamp: timestamp, note: note.trimmed)
        guard draft != baseline else { return }
        // Only a changed value is saved: the field holds the weight rounded
        // in the display unit, and converting that back would change the
        // stored weight when only the time or note changed.
        let kilograms = draft.value != baseline.value ? unit.kilograms(from: value) : nil
        let savedNote = draft.note.isEmpty ? nil : draft.note
        modelContext.edit(undoManager: undoManager) {
            // Bumps the Health sync version, so Health gets the edit.
            try? weight.update(kilograms: kilograms, timestamp: draft.timestamp, note: .some(savedNote))
        }
        undoManager?.setActionName(String(localized: "Change Weight"))
        baseline = draft
    }
}
