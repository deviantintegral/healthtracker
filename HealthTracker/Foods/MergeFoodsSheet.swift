import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Chooses which of several duplicate foods to keep and explains the merge:
/// logged foods move to the kept food with their logged nutrition unchanged,
/// its blank photo, brand and notes are filled from the others, it stays a
/// favourite if any of them was one, and the others are removed.
struct MergeFoodsSheet: View {
    /// Applies the merge. The presenting view does it, in one edit on its
    /// window's undo manager, so the whole merge is one undo step there.
    let onMerge: (FoodMerge) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    /// By name, so the list reads the same however the foods were selected.
    private let foods: [Food]
    @State private var keptID: PersistentIdentifier?

    init(foods: [Food], onMerge: @escaping (FoodMerge) -> Void) {
        self.foods = foods.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        self.onMerge = onMerge
        // The most-logged food is the likeliest one to keep.
        let mostLogged = foods.enumerated().max {
            $0.element.loggedEntryCount != $1.element.loggedEntryCount
                ? $0.element.loggedEntryCount < $1.element.loggedEntryCount
                : $0.offset > $1.offset
        }
        _keptID = State(initialValue: mostLogged?.element.persistentModelID)
    }

    /// Set once the merge is applied, so the sheet doesn't read the deleted
    /// foods while it closes.
    @State private var merged = false

    /// Foods still in the store. Another window can merge or delete one
    /// while this sheet is open; reading a deleted model's values can trap.
    private var liveFoods: [Food] {
        merged ? [] : foods.filter { !$0.isDeleted && $0.modelContext != nil }
    }

    private var kept: Food? { liveFoods.first { $0.persistentModelID == keptID } }

    private var plan: FoodMerge? { kept.map { FoodMerge(keeping: $0, merging: liveFoods) } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(liveFoods) { food in
                        KeepRow(food: food, energyUnit: energyUnit, isKept: food.persistentModelID == keptID) {
                            keptID = food.persistentModelID
                        }
                    }
                } header: {
                    Text("Food to Keep")
                } footer: {
                    Text("The other foods are merged into the one you keep.")
                }

                if let plan {
                    Section("What Happens") {
                        if plan.createsLoop {
                            Label {
                                Text("\(plan.kept.name) is a recipe that contains one of these foods, so merging would make it contain itself. Keep another food, or remove that ingredient first.")
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                            }
                            .accessibilityIdentifier("merge-loop")
                        } else {
                            Text(summary(of: plan))
                                .accessibilityIdentifier("merge-summary")
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Merge Foods")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Merge") { merge() }
                        .disabled(plan?.createsLoop ?? true)
                        .accessibilityIdentifier("merge-confirm")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, idealWidth: 520, minHeight: 380, idealHeight: 460)
        #endif
    }

    private func merge() {
        guard let plan, !plan.createsLoop else { return }
        merged = true
        onMerge(plan)
        dismiss()
    }

    /// The merge in plain words: "3 logged foods will point to Cheerios.
    /// Their logged nutrition doesn't change. 1 food will be deleted.
    /// Cheerios gets the photo from Cheerios Original."
    private func summary(of merge: FoodMerge) -> String {
        let name = merge.kept.name
        var sentences: [String] = []
        switch merge.repointedEntryCount {
        case 0:
            sentences.append(String(localized: "No logged foods need to move."))
        case 1:
            sentences.append(String(localized: "1 logged food will point to \(name). Its logged nutrition doesn’t change."))
        case let count:
            sentences.append(String(localized: "\(count) logged foods will point to \(name). Their logged nutrition doesn’t change."))
        }
        switch merge.repointedIngredientCount {
        case 0:
            break
        case 1:
            sentences.append(String(localized: "1 recipe ingredient will use \(name), and its recipe is recalculated."))
        case let count:
            sentences.append(String(localized: "\(count) recipe ingredients will use \(name), and their recipes are recalculated."))
        }
        let removed = merge.merged.count
        sentences.append(removed == 1
            ? String(localized: "1 food will be deleted.")
            : String(localized: "\(removed) foods will be deleted."))
        for (field, donor) in merge.filled {
            let sentence = switch field {
            case .thumbnail: String(localized: "\(name) gets the photo from \(donor.name).")
            case .brand: String(localized: "\(name) gets the brand \(donor.brand ?? "") from \(donor.name).")
            case .notes: String(localized: "\(name) gets the notes from \(donor.name).")
            case .recipeMethod: String(localized: "\(name) gets the method from \(donor.name).")
            case .recipeSourceURL: String(localized: "\(name) gets the source link from \(donor.name).")
            case .rating: String(localized: "\(name) gets the rating from \(donor.name).")
            }
            sentences.append(sentence)
        }
        if merge.makesFavorite {
            sentences.append(String(localized: "\(name) becomes a favourite."))
        }
        return sentences.joined(separator: " ")
    }
}

/// A food that could be kept, chosen like a radio button.
private struct KeepRow: View {
    let food: Food
    let energyUnit: EnergyUnit
    let isKept: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 10) {
                Image(systemName: isKept ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isKept ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .imageScale(.large)
                    .accessibilityHidden(true)
                if let thumbnail = food.thumbnailData {
                    FoodThumbnail(data: thumbnail, name: food.name, identifierPrefix: "merge-thumbnail")
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name)
                        .foregroundStyle(.primary)
                    if let brand = food.brand {
                        Text(brand)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text(verbatim: "\(food.energySummary(in: energyUnit)) · \(food.loggedDescription)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isKept ? .isSelected : [])
        .accessibilityHint(isKept ? "" : String(localized: "Keeps this food and merges the others into it."))
        .accessibilityIdentifier("merge-keep-\(food.name)")
    }
}

extension FocusedValues {
    /// Set by a window's Foods list when 2 or more foods are selected.
    @Entry var mergeFoods: MergeFoodsAction?
}

/// Opens the Merge Foods sheet for the focused window's selection.
struct MergeFoodsAction {
    let perform: () -> Void
}

/// Edit > Merge Foods… (⇧⌘M) for the focused window's selected foods.
struct MergeFoodsCommands: Commands {
    @FocusedValue(\.mergeFoods) private var mergeFoods
    @FocusedValue(\.openForms) private var openForms

    var body: some Commands {
        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Merge Foods…") { openForms.ifNoFormIsOpen { mergeFoods?.perform() } }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                .disabled(mergeFoods == nil)
        }
    }
}
