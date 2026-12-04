import HealthCore
import HealthStore
import LabelScanning
import SwiftData
import SwiftUI

/// The food library: search, add, edit and delete foods.
struct FoodsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(Food.byName) private var foods: [Food]
    @Binding var newItem: NewItem?

    @State private var searchText = ""
    @State private var selection = Set<PersistentIdentifier>()
    @State private var sheet: FoodSheet?
    @SceneStorage("foodsFavoritesOnly") private var favoritesOnly = false

    private var filteredFoods: [Food] {
        foods.filter { (!favoritesOnly || $0.isFavorite) && $0.matches(searchText) }
    }

    var body: some View {
        List(selection: $selection) {
            ForEach(filteredFoods) { food in
                FoodRow(food: food, energyUnit: energyUnit)
                    .swipeActions(edge: .leading) {
                        Button(Favorites.title(for: [food]), systemImage: Favorites.systemImage(for: [food])) {
                            Favorites.toggle([food], in: modelContext, undoManager: undoManager)
                        }
                        .tint(.yellow)
                    }
            }
            .onDelete { offsets in
                delete(offsets.map { filteredFoods[$0] })
            }
        }
        .contextMenu(forSelectionType: PersistentIdentifier.self) { ids in
            Button("Edit…") { sheet = food(for: ids.first).map(FoodSheet.edit) }
                .disabled(ids.count != 1)
            let chosen = ids.compactMap(food(for:))
            if !chosen.isEmpty {
                Button(Favorites.title(for: chosen), systemImage: Favorites.systemImage(for: chosen)) {
                    Favorites.toggle(chosen, in: modelContext, undoManager: undoManager)
                }
            }
            Button("Delete", role: .destructive) { delete(ids.compactMap(food(for:))) }
        } primaryAction: { ids in
            sheet = food(for: ids.first).map(FoodSheet.edit)
        }
        #if os(macOS)
        .onDeleteCommand { delete(selection.compactMap(food(for:))) }
        // Photos dropped, pasted or imported from an iPhone start a scan.
        .importsImages { images in
            if !images.isEmpty { sheet = .scan(ScanStart(images: images)) }
        }
        #endif
        .searchable(text: $searchText, prompt: "Search Foods")
        .overlay {
            if foods.isEmpty {
                ContentUnavailableView {
                    Label("No Foods", systemImage: AppSection.foods.systemImage)
                } description: {
                    Text("Add a food from its nutrition label.")
                }
            } else if filteredFoods.isEmpty && !searchText.trimmed.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else if filteredFoods.isEmpty {
                ContentUnavailableView {
                    Label("No Favourites", systemImage: "star")
                } description: {
                    Text("Star a food to keep it here and at the top of Add Food.")
                }
                .accessibilityIdentifier("foods-no-favorites")
            }
        }
        .navigationTitle(AppSection.foods.title)
        .toolbar {
            ToolbarItem {
                Toggle(isOn: $favoritesOnly) {
                    Label("Favourites", systemImage: favoritesOnly ? "star.fill" : "star")
                }
                .toggleStyle(.button)
                .help(favoritesOnly ? "Show All Foods" : "Show Only Favourites")
                .accessibilityIdentifier("foods-favorites-filter")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("New Food", systemImage: "plus") { sheet = .new }
                    .accessibilityIdentifier("add-food")
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Scan Label", systemImage: "text.viewfinder") { sheet = .scan(ScanStart()) }
                    .accessibilityIdentifier("scan-label")
            }
        }
        // One sheet per screen: separate sheet modifiers on one view, or on a
        // view and its ancestor, don't reliably present on macOS.
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .new:
                NewFoodSheet()
            case .edit(let food):
                FoodForm(title: String(localized: "Edit Food"), draft: FoodDraft(food: food)) { draft in
                    modelContext.edit(undoManager: undoManager) { draft.apply(to: food) }
                }
            case .scan(let start):
                CaptureSheet(initialImages: start.images, choosesFiles: start.choosesFiles)
            }
        }
        .focusedFavoriteTarget(selectedFoods, context: modelContext, undoManager: undoManager)
        .onNewItem(.food, request: $newItem) { sheet = .new }
        // Stub mode (UI tests) skips the open panel, which tests can't drive.
        .onNewItem(.foodFromPhotos, request: $newItem) { sheet = .scan(ScanStart(choosesFiles: !LabelScanService.isStubbed)) }
        // The toolbar buttons (New Food, Scan Label) set `sheet`; see `observes(_:)`.
        .observes(sheet == nil)
    }

    private var selectedFoods: [Food] { selection.compactMap(food(for:)) }

    private func food(for id: PersistentIdentifier?) -> Food? {
        foods.first { $0.persistentModelID == id }
    }

    private func delete(_ foods: [Food]) {
        modelContext.edit(undoManager: undoManager) {
            for food in foods {
                modelContext.delete(food)
            }
        }
        selection.removeAll()
    }
}

private enum FoodSheet: Identifiable {
    case new
    case edit(Food)
    case scan(ScanStart)

    var id: AnyHashable {
        switch self {
        case .new: AnyHashable("new")
        case .edit(let food): AnyHashable(food.persistentModelID)
        case .scan(let start): AnyHashable(start.id)
        }
    }
}

/// How a scan starts: empty, with photos, or with the file picker open.
struct ScanStart: Identifiable {
    let id = UUID()
    var images: [CGImage] = []
    var choosesFiles = false
}

/// The New Food form, used by the Foods toolbar and File > New Food.
struct NewFoodSheet: View {
    var draft = FoodDraft()

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        FoodForm(title: String(localized: "New Food"), draft: draft) { draft in
            modelContext.edit(undoManager: undoManager) {
                modelContext.insert(draft.makeFood())
            }
        }
    }
}

private struct FoodRow: View {
    let food: Food
    let energyUnit: EnergyUnit

    var body: some View {
        HStack(spacing: 10) {
            if let thumbnail = food.thumbnailData {
                FoodThumbnail(data: thumbnail, name: food.name)
            }
            details
            if food.isFavorite {
                Spacer()
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel("Favourite")
                    .accessibilityIdentifier("food-favorite-\(food.name)")
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(food.name)
            HStack(spacing: 4) {
                if let brand = food.brand {
                    Text(brand)
                    Text(verbatim: "·")
                }
                Text(summary)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("food-row-\(food.name)")
    }

    private var summary: String {
        let energy = food.nutrients[.energy].map { energyUnit.format(kilocalories: $0) } ?? String(localized: "Energy unknown")
        return switch food.labelBasis {
        case .serving(let serving): "\(energy) per \(serving.name)"
        case .per100Grams: "\(energy) per 100 g"
        case .per100Milliliters: "\(energy) per 100 ml"
        }
    }
}

/// The product photo kept from a label scan, decoded off the row's body.
private struct FoodThumbnail: View {
    let data: Data
    let name: String
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .frame(width: 40, height: 40)
        .clipShape(.rect(cornerRadius: 6))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Product photo")
        .accessibilityIdentifier("food-thumbnail-\(name)")
        .task(id: data) {
            image = LabelImage.load(data: data, maxPixelSize: 120)
        }
    }
}
