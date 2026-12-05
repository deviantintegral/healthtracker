import HealthStore
import SwiftData
import SwiftUI

/// Body weight history, newest first.
struct WeightView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.bodyWeightUnit) private var unit: BodyWeightUnit = .localeDefault
    @Query(WeightEntry.newestFirst) private var weights: [WeightEntry]
    @Binding var newItem: NewItem?
    /// The window's Show/Hide Inspector choice (see `sectionInspector`).
    @Binding var inspectorShown: Bool

    @State private var selection = Set<PersistentIdentifier>()
    @State private var sheet: WeightSheet?

    var body: some View {
        List(selection: $selection) {
            ForEach(weights) { weight in
                WeightRow(weight: weight, unit: unit)
                    .siriEntity(weight)
                    // Health-origin weights are read-only: HealthKit only
                    // lets the app delete its own samples.
                    .deleteDisabled(weight.isReadOnly)
            }
            .onDelete { offsets in delete(offsets.map { weights[$0] }) }
        }
        .contextMenu(forSelectionType: PersistentIdentifier.self) { ids in
            let editable = editableWeights(ids)
            // Only Health weights selected: no menu, as they're read-only.
            if ids.isEmpty || !editable.isEmpty {
                Button("Edit…") { sheet = editable.first.map(WeightSheet.edit) }
                    .disabled(ids.count != 1 || editable.count != 1)
                Button("Delete", role: .destructive) { delete(editable) }
            }
        } primaryAction: { ids in
            guard ids.count == 1 else { return }
            sheet = editableWeights(ids).first.map(WeightSheet.edit)
        }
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
        .navigationTitle(AppSection.weight.title)
        // Before the sheet: wrapping `.sheet` in the inspector kept File >
        // New Weight Entry's form from appearing on the Mac.
        .sectionInspector(isPresented: $inspectorShown) { InspectorEmptyState() }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Weight Entry", systemImage: "plus") { sheet = .new }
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
