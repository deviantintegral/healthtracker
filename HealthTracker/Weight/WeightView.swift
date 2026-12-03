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

    @State private var selection = Set<PersistentIdentifier>()
    @State private var sheet: WeightSheet?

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
            Button("Edit…") { sheet = weight(for: ids.first).map(WeightSheet.edit) }
                .disabled(ids.count != 1)
            Button("Delete", role: .destructive) { delete(ids.compactMap(weight(for:))) }
        } primaryAction: { ids in
            sheet = weight(for: ids.first).map(WeightSheet.edit)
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
