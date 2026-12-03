import HealthStore
import SwiftData
import SwiftUI

/// Body weight history, newest first.
struct WeightView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.bodyWeightUnit) private var unit: BodyWeightUnit = .localeDefault
    @Query(WeightEntry.newestFirst) private var weights: [WeightEntry]

    @State private var selection = Set<PersistentIdentifier>()
    @State private var editing: WeightEntry?
    @State private var adding = false

    var body: some View {
        List(selection: $selection) {
            ForEach(weights) { weight in
                LabeledContent {
                    Text(unit.format(kilograms: weight.kilograms))
                        .accessibilityIdentifier("weight-row-value")
                } label: {
                    Text(weight.timestamp.formatted(date: .abbreviated, time: .shortened))
                    if let note = weight.note {
                        Text(note)
                    }
                }
            }
            .onDelete { offsets in delete(offsets.map { weights[$0] }) }
        }
        .contextMenu(forSelectionType: PersistentIdentifier.self) { ids in
            Button("Edit…") { editing = weight(for: ids.first) }
                .disabled(ids.count != 1)
            Button("Delete", role: .destructive) { delete(ids.compactMap(weight(for:))) }
        } primaryAction: { ids in
            editing = weight(for: ids.first)
        }
        #if os(macOS)
        .onDeleteCommand { delete(selection.compactMap(weight(for:))) }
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
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Weight Entry", systemImage: "plus") { adding = true }
                    .accessibilityIdentifier("add-weight")
            }
        }
        .sheet(isPresented: $adding) { WeightForm() }
        .sheet(item: $editing) { WeightForm(weight: $0) }
    }

    private func weight(for id: PersistentIdentifier?) -> WeightEntry? {
        weights.first { $0.persistentModelID == id }
    }

    private func delete(_ entries: [WeightEntry]) {
        modelContext.edit(undoManager: undoManager) {
            for entry in entries { modelContext.delete(entry) }
        }
        selection.removeAll()
    }
}
