import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Body weight history, newest first.
struct WeightView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.bodyWeightUnit) private var unit: BodyWeightUnit = .localeDefault
    @Query(WeightEntry.newestFirst) private var weights: [WeightEntry]
    // Not drawn: they make the goal header reload when the goal, the calorie
    // goal (a projection uses it) or a weight changes. Logged food isn't
    // watched (it only sharpens the maintenance estimate); the header
    // reloads whenever the screen appears.
    @Query private var weightGoals: [WeightGoal]
    @Query private var calorieGoals: [CalorieGoal]
    @Binding var newItem: NewItem?
    /// The window's Show/Hide Inspector choice (see `sectionInspector`).
    @Binding var inspectorShown: Bool

    @Environment(\.inspectorAvailable) private var usesInspector

    @State private var selection = Set<PersistentIdentifier>()
    @State private var sheet: WeightSheet?
    @State private var pendingFocus: WeightInspectorField?
    /// The weight goal's progress; `nil` without a goal.
    @State private var goalSummary: WeightGoalSummary?
    /// The Undo banner after a delete (iOS).
    @State private var undoOffer: UndoOffer?

    var body: some View {
        List(selection: $selection) {
            if let goalSummary {
                WeightGoalHeader(summary: goalSummary, unit: unit, identifier: "weight.goalHeader")
                    .selectionDisabled()
            }
            ForEach(weights) { weight in
                WeightRow(weight: weight, unit: unit)
                    .siriEntity(weight)
                    // Health-origin weights are read-only: HealthKit only
                    // lets the app delete its own samples.
                    .deleteDisabled(weight.isReadOnly)
            }
            .onDelete { offsets in delete(offsets.map { weights[$0] }) }
        }
        // On iPad with the inspector there is no primary action, so a tap
        // selects (as in the Log) instead of opening an editor.
        .contextMenu(forSelectionType: PersistentIdentifier.self, menu: menu, primaryAction: listPrimaryAction)
        #if os(macOS)
        // Edit > Delete and ⌫ skip Health weights, and are disabled when
        // only Health weights are selected.
        .onDeleteCommand(perform: deleteSelectionCommand)
        #endif
        .overlay {
            if weights.isEmpty {
                ContentUnavailableView {
                    Label("No Weights", systemImage: AppSection.weight.systemImage)
                } description: {
                    Text("Record your weight to track it over time.")
                }
            }
        }
        .undoBanner($undoOffer, undoManager: undoManager)
        .navigationTitle(AppSection.weight.title)
        // Before the sheet: wrapping `.sheet` in the inspector kept File >
        // New Weight Entry's form from appearing on the Mac.
        .sectionInspector(isPresented: $inspectorShown) { inspector }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Weight Entry", systemImage: "plus") { sheet = .new }
                    .screenTip(WeightTip.init)
                    .accessibilityIdentifier("add-weight")
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .new: WeightForm()
            case .edit(let weight): WeightForm(weight: weight)
            }
        }
        .onNewItem(.weight, request: $newItem) { sheet = .new }
        // The toolbar button sets `sheet`; see `observes(_:)`.
        .observes(sheet == nil)
        .task(id: goalKey) {
            goalSummary = try? WeightGoalStatus.load(today: .today, in: modelContext).summary
        }
        .onChange(of: usesInspector) { _, available in
            if !available { selection.removeAll() }
        }
        // Undo of an insert, or sync, can remove a selected weight.
        .onChange(of: weights.map(\.persistentModelID)) { _, ids in
            let remaining = selection.intersection(ids)
            if remaining != selection { selection = remaining }
        }
    }

    /// Changes when anything the goal header reads does.
    private var goalKey: Int {
        var hasher = Hasher()
        for goal in weightGoals {
            hasher.combine(goal.goalKilograms)
            hasher.combine(goal.startKilograms)
            hasher.combine(goal.targetDay)
            hasher.combine(goal.updatedAt)
        }
        for goal in calorieGoals {
            hasher.combine(goal.persistentModelID)
            hasher.combine(goal.kilocalories)
        }
        for weight in weights {
            hasher.combine(weight.persistentModelID)
            hasher.combine(weight.kilograms)
            hasher.combine(weight.timestamp)
        }
        return hasher.finalize()
    }

    /// The selected weight, or what to show for none or several.
    @ViewBuilder
    private var inspector: some View {
        let selected = weights.filter { selection.contains($0.persistentModelID) }
        if selected.count > 1 {
            InspectorMultipleSelection(count: selected.count)
        } else if let weight = selected.first {
            WeightInspector(weight: weight, undoManager: undoManager, pendingFocus: $pendingFocus)
                .id(weight.persistentModelID)
        } else {
            InspectorEmptyState(hint: "Select a weight to see or change it.")
        }
    }

    @ViewBuilder
    private func menu(_ ids: Set<PersistentIdentifier>) -> some View {
        let editable = editableWeights(ids)
        // Only Health weights selected: no menu, as they're read-only.
        if ids.isEmpty || !editable.isEmpty {
            Button("Edit…") { if let weight = editable.first { edit(weight) } }
                .disabled(ids.count != 1 || editable.count != 1)
            Button("Delete", role: .destructive) { delete(editable) }
        }
    }

    private var listPrimaryAction: ((Set<PersistentIdentifier>) -> Void)? {
        #if os(iOS)
        if usesInspector { return nil }
        #endif
        return { ids in primaryAction(ids) }
    }

    /// Double-click and Return. A Health weight has no editor, so it is
    /// only selected.
    private func primaryAction(_ ids: Set<PersistentIdentifier>) {
        guard ids.count == 1 else { return }
        if let weight = editableWeights(ids).first { edit(weight) }
    }

    /// Opens the weight for editing: in the inspector, with focus on the
    /// value, where there is one; otherwise in the form.
    private func edit(_ weight: WeightEntry) {
        if usesInspector {
            selection = [weight.persistentModelID]
            inspectorShown = true
            pendingFocus = .value
        } else {
            sheet = .edit(weight)
        }
    }

    /// The app-origin weights among `ids`; Health weights are read-only.
    private func editableWeights(_ ids: Set<PersistentIdentifier>) -> [WeightEntry] {
        weights.filter { ids.contains($0.persistentModelID) && !$0.isReadOnly }
    }

    #if os(macOS)
    private var deleteSelectionCommand: (() -> Void)? {
        let entries = editableWeights(selection)
        guard !entries.isEmpty else { return nil }
        return { delete(entries) }
    }
    #endif

    /// Deletes app-origin weights through `HealthRecords`, which records a
    /// tombstone so their Health samples are deleted too. Health weights
    /// are skipped.
    private func delete(_ entries: [WeightEntry]) {
        let deletable = entries.filter { !$0.isReadOnly }
        guard !deletable.isEmpty else { return }
        modelContext.edit(undoManager: undoManager) {
            for entry in deletable {
                try? HealthRecords.delete(entry, in: modelContext)
            }
        }
        selection.removeAll()
        let count = deletable.count
        undoOffer = UndoOffer.after(
            actionName: count == 1 ? String(localized: "Delete Weight") : String(localized: "Delete Weights"),
            message: count == 1 ? String(localized: "Deleted Weight") : String(localized: "Deleted \(count) Weights"),
            undoManager: undoManager
        )
    }
}

/// One weight. A weight imported from Health shows its source and says
/// where to delete it.
private struct WeightRow: View {
    let weight: WeightEntry
    let unit: BodyWeightUnit

    var body: some View {
        if weight.isReadOnly {
            content
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("weight-row-health")
        } else {
            content
        }
    }

    private var content: some View {
        LabeledContent {
            Text(unit.format(kilograms: weight.kilograms))
                .accessibilityIdentifier("weight-row-value")
        } label: {
            Text(weight.timestamp.formatted(date: .abbreviated, time: .shortened))
            if let note = weight.note {
                Text(note)
            }
            if weight.isReadOnly {
                Text("From \(weight.healthSourceName ?? String(localized: "Apple Health"))")
            }
        }
    }
}

private extension WeightEntry {
    /// Imported from another Health source, so read-only in the app.
    var isReadOnly: Bool { origin == .health }
}

private enum WeightSheet: Identifiable {
    case new
    case edit(WeightEntry)

    var id: PersistentIdentifier? {
        switch self {
        case .new: nil
        case .edit(let weight): weight.persistentModelID
        }
    }
}
