import HealthCore
import HealthCoreReferenceData
import HealthStore
import SwiftData
import SwiftUI

/// Searches the bundled reference foods off the main thread. The catalogue
/// is decoded on first use (a few megabytes of JSON), so the first search
/// takes a moment and every later one is quick.
enum ReferenceSearch {
    /// The pause in typing before a search runs.
    static let debounce = Duration.milliseconds(120)

    /// The catalogue, decoded in the background the first time.
    static func catalogue() async -> ReferenceCatalogue? {
        await Task.detached(priority: .userInitiated) { ReferenceCatalogue.bundled }.value
    }

    /// Matches for `text`, the user's region's source first, leaving out
    /// reference foods the user already has a copy of.
    static func results(for text: String, excluding copied: Set<String>) async -> ReferenceResults {
        guard !text.trimmed.isEmpty else { return ReferenceResults(query: text) }
        // Typing replaces this task; wait for a pause before searching.
        try? await Task.sleep(for: debounce)
        guard !Task.isCancelled else { return ReferenceResults() }
        let region = Locale.current.region?.identifier
        let foods = await Task.detached(priority: .userInitiated) {
            ReferenceCatalogue.bundled?.search(text, region: region, excluding: copied) ?? []
        }.value
        return ReferenceResults(query: text, foods: foods)
    }

    /// The reference IDs of the user's copies.
    static func copiedIDs(_ foods: [Food]) -> Set<String> {
        Set(foods.compactMap(\.referenceID))
    }
}

/// What a search found, and for which text, so a list can tell a finished
/// search with no matches from one still running.
struct ReferenceResults: Equatable {
    var query: String?
    var foods: [ReferenceFood] = []

    func isCurrent(for text: String) -> Bool { query == text }
}

/// The search a list runs: its text and the copies to leave out.
struct ReferenceQuery: Equatable {
    var text: String
    var copied: Set<String>
}

/// Copying reference foods into the user's foods, each as one undoable
/// change through `ReferenceFoodStore`.
@MainActor
enum ReferenceFoodActions {
    /// Copies `references` (or finds the existing copies) as one undoable
    /// change, and returns the copies.
    @discardableResult
    static func addToMyFoods(_ references: [ReferenceFood], in context: ModelContext, undoManager: UndoManager?) -> [Food] {
        guard !references.isEmpty else { return [] }
        let foods = context.edit(undoManager: undoManager) {
            references.map { ReferenceFoodStore.food(for: $0, in: context) }
        }
        undoManager?.setActionName(String(localized: "Add to My Foods"))
        return foods
    }

    /// Copies `references` and favourites the copies, in one step.
    static func favorite(_ references: [ReferenceFood], in context: ModelContext, undoManager: UndoManager?) {
        guard !references.isEmpty else { return }
        context.edit(undoManager: undoManager) {
            for reference in references {
                ReferenceFoodStore.food(for: reference, in: context).isFavorite = true
            }
        }
        undoManager?.setActionName(String(localized: "Favourite"))
    }
}

extension ReferenceDataset {
    /// The row's tag: "Canada", "USDA Foundation", "USDA SR Legacy", "USDA
    /// Survey" or "UK".
    var localizedTag: String {
        switch self {
        case .cnf: String(localized: "Canada")
        case .fdcFoundation: String(localized: "USDA Foundation")
        case .fdcSRLegacy: String(localized: "USDA SR Legacy")
        case .fdcSurvey: String(localized: "USDA Survey")
        case .cofid: String(localized: "UK")
        }
    }

    /// The dataset's full name, for VoiceOver and the detail screen.
    var localizedName: String {
        switch self {
        case .cnf: String(localized: "Canadian Nutrient File, Health Canada")
        case .fdcFoundation: String(localized: "USDA FoodData Central, Foundation Foods")
        case .fdcSRLegacy: String(localized: "USDA FoodData Central, SR Legacy")
        case .fdcSurvey: String(localized: "USDA FoodData Central, Survey (FNDDS)")
        case .cofid: String(localized: "UK Composition of Foods Integrated Dataset (CoFID)")
        }
    }
}

/// Where a copied food's values came from, such as "Canadian Nutrient File,
/// Health Canada, 2026 · food code 1696".
enum ReferenceSourceText {
    static func line(forReferenceID id: String, in catalogue: ReferenceCatalogue?) -> String {
        let code = ReferenceFood.sourceCode(ofID: id)
        let info = ReferenceFood.source(ofID: id).flatMap { catalogue?.source($0) }
        switch ReferenceFood.source(ofID: id) {
        case .cnf:
            let citation = info?.citation ?? String(localized: "Canadian Nutrient File, Health Canada")
            return String(localized: "\(citation) · food code \(code)")
        case .fdc where id.hasPrefix("\(ReferenceDataset.fdcSurvey.idPrefix):"):
            // FNDDS foods keep their FNDDS food code, not an FDC ID.
            return String(localized: "\(ReferenceDataset.fdcSurvey.localizedName) · food code \(code)")
        case .fdc:
            let name = catalogue?.food(id: id)?.dataset.localizedName ?? String(localized: "USDA FoodData Central")
            return String(localized: "\(name) · FDC ID \(code)")
        case .cofid:
            let name = info.map { "CoFID \($0.version), \($0.publisher)" } ?? "CoFID"
            return String(localized: "\(name) · food code \(code)")
        case nil:
            return id
        }
    }

    /// The note shown with CoFID carbohydrate values.
    static let excludesFibre = String(localized: "UK figures exclude fibre.")
}

/// A reference food's source as a small tag. VoiceOver reads the full name.
struct ReferenceSourceTag: View {
    let dataset: ReferenceDataset

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Text(dataset.localizedTag)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .foregroundStyle(.secondary)
            .background(.quaternary, in: shape)
            .accessibilityLabel(String(localized: "Source: \(dataset.localizedName)"))
    }

    /// At accessibility sizes the tag can take two lines, which a capsule's
    /// round ends would cut into.
    private var shape: AnyShape {
        dynamicTypeSize.isAccessibilitySize ? AnyShape(RoundedRectangle(cornerRadius: 10)) : AnyShape(Capsule())
    }
}

/// A reference food in a list: its name (wrapping, never truncated), its
/// source tag and its energy, for one item of the food when the source
/// has one ("95 kcal per 1 medium fruit (182 g)") and per 100 g otherwise.
struct ReferenceFoodRow: View {
    let food: ReferenceFood
    let energyUnit: EnergyUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(food.name)
                .fixedSize(horizontal: false, vertical: true)
            AdaptiveRow(spacing: 6) {
                ReferenceSourceTag(dataset: food.dataset)
                Text(energyText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var energyText: String {
        if let portion = food.naturalPortion, let kilocalories = food.kilocalories(in: portion) {
            return String(localized: "\(energyUnit.format(kilocalories: kilocalories)) per \(PortionText.natural(portion))")
        }
        let energy = food.nutrients[.energy].map { energyUnit.format(kilocalories: $0) } ?? String(localized: "Energy unknown")
        return String(localized: "\(energy) per 100 g")
    }
}

/// A star that copies a reference food into the user's foods and
/// favourites the copy, in one undoable step.
struct ReferenceFavoriteButton: View {
    let food: ReferenceFood

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        Button {
            ReferenceFoodActions.favorite([food], in: modelContext, undoManager: undoManager)
        } label: {
            Label("Add to Favourites", systemImage: "star")
                .labelStyle(.iconOnly)
                // `Color.secondary`: see `FavoriteButton`.
                .foregroundStyle(Color.secondary)
                .minimumHitTarget()
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(String(localized: "Add \(food.name) to Favourites"))
        .accessibilityIdentifier("reference-star-\(food.id)")
    }
}

/// The Reference Foods section shared by Foods, Add Food and Add
/// Ingredient while searching.
struct ReferenceFoodsSection<Row: View>: View {
    let results: [ReferenceFood]
    @ViewBuilder let row: (ReferenceFood) -> Row

    var body: some View {
        if !results.isEmpty {
            Section {
                ForEach(results) { food in
                    row(food)
                }
            } header: {
                Text("Reference Foods")
                    .accessibilityIdentifier("reference-foods-header")
            } footer: {
                Text("Foods from Health Canada, USDA and UK data. Using one adds it to My Foods.")
            }
        }
    }
}

/// A read-only reference food: its values per 100 g, portions and source,
/// with Add to My Foods.
struct ReferenceFoodDetail: View {
    let food: ReferenceFood
    let onAdd: () -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @State private var source: ReferenceSourceInfo?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(food.name)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("reference-detail-name")
                    LabeledContent("Source") {
                        Text(food.dataset.localizedName)
                            .multilineTextAlignment(.trailing)
                    }
                }

                ReferenceFoodSections(food: food, source: source, energyUnit: energyUnit)
            }
            .formStyle(.grouped)
            .accessibilityIdentifier("reference-detail")
            .navigationTitle("Reference Food")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add to My Foods", action: onAdd)
                        .accessibilityIdentifier("reference-add")
                }
            }
            .task {
                source = await ReferenceSearch.catalogue()?.source(food.source)
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, idealWidth: 480, minHeight: 480, idealHeight: 600)
        #endif
    }
}

/// A reference food's nutrition per 100 g, portions and data source, as
/// `Section`s for a `Form`. Shared by the detail sheet and the inspector.
struct ReferenceFoodSections: View {
    let food: ReferenceFood
    let source: ReferenceSourceInfo?
    let energyUnit: EnergyUnit

    var body: some View {
        Section("Nutrition per 100 g") {
            LabeledContent("Energy", value: food.nutrients[.energy].map { energyUnit.format(kilocalories: $0) } ?? "—")
            ForEach(food.nutrients.knownNutrients.filter { $0 != .energy }) { nutrient in
                LabeledContent {
                    Text(nutrient.format(food.nutrients[nutrient] ?? 0))
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nutrient.name)
                        if nutrient == .totalCarbohydrate, food.carbohydrateExcludesFibre {
                            Text(ReferenceSourceText.excludesFibre)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("reference-excludes-fibre")
                        }
                    }
                    .padding(.leading, CGFloat(nutrient.labelIndent) * 12)
                }
            }
        }

        Section {
            if food.portions.isEmpty {
                Text("No household measures. Log this food in grams.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(food.portions, id: \.name) { portion in
                    LabeledContent(PortionText.tidied(portion.name), value: "\((portion.grams ?? 0).formatted()) g")
                }
            }
        } header: {
            Text("Portions")
        }

        if let source {
            Section("Data Source") {
                Text(source.citation)
                Text(source.endorsement)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let url = URL(string: source.licenceURL) {
                    Link(source.licenceName, destination: url)
                }
            }
        }
    }
}

/// The inspector's view of a selected reference food, with Add to My Foods.
struct ReferenceFoodInspector: View {
    let food: ReferenceFood
    let onAdd: () -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @State private var source: ReferenceSourceInfo?

    var body: some View {
        InspectorPane(title: food.name, summary: food.dataset.localizedName) {
            // At the top, where it stays in reach above the nutrients.
            Section {
                Button("Add to My Foods", systemImage: "plus", action: onAdd)
                    .accessibilityIdentifier("inspector-reference-add")
            }
            ReferenceFoodSections(food: food, source: source, energyUnit: energyUnit)
        }
        .task(id: food.id) {
            source = await ReferenceSearch.catalogue()?.source(food.source)
        }
    }
}

/// What Food > Add to My Foods acts on in the focused window: the reference
/// foods, or the restaurant food, selected in Foods.
struct ReferenceTarget {
    /// A restaurant food is confirmed before it's added, so the command
    /// gets an ellipsis.
    var asksFirst = false
    let add: () -> Void
}

extension FocusedValues {
    @Entry var referenceTarget: ReferenceTarget?
}

/// The Food form's read-only Source row for a copied reference food, such
/// as "Canadian Nutrient File, Health Canada, 2026 · food code 1696".
struct ReferenceSourceSection: View {
    let referenceID: String

    @State private var catalogue: ReferenceCatalogue?

    var body: some View {
        Section {
            LabeledContent("Source") {
                Text(ReferenceSourceText.line(forReferenceID: referenceID, in: catalogue))
                    .multilineTextAlignment(.trailing)
                    .textSelection(.enabled)
            }
            .accessibilityIdentifier("food-source")
            if ReferenceFood.source(ofID: referenceID) == .cofid {
                Text(ReferenceSourceText.excludesFibre)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("food-source-excludes-fibre")
            }
        } footer: {
            Text("Copied from a Reference Food. Your changes stay with your copy.")
        }
        .task {
            catalogue = await ReferenceSearch.catalogue()
        }
    }
}

/// Credits for the bundled reference foods and barcode files, read from
/// their headers so they always match the shipped data.
struct FoodDataSourcesView: View {
    @State private var sources: [ReferenceSourceInfo]?
    @State private var barcodeSources: [BarcodeSourceInfo] = []

    var body: some View {
        Form {
            if let sources {
                ForEach(ordered(sources)) { source in
                    Section {
                        LabeledContent("Publisher", value: source.publisher)
                        LabeledContent("Version", value: source.version)
                        Text(source.citation)
                            .textSelection(.enabled)
                        if let url = URL(string: source.licenceURL) {
                            Link(source.licenceName, destination: url)
                        }
                        Text(source.attribution)
                        Text(source.endorsement)
                            .foregroundStyle(.secondary)
                        if let terms = source.terms {
                            Text(terms)
                                .foregroundStyle(.secondary)
                        }
                        if let url = URL(string: source.homepage) {
                            Link("Website", destination: url)
                        }
                    } header: {
                        Text(source.name)
                            .accessibilityIdentifier("food-data-source-\(source.id.rawValue)")
                    }
                }
                ForEach(barcodeSources, id: \.id) { source in
                    barcodeSection(source)
                }
                Section {
                    Text("Reference Foods are for general information only and are not medical advice. Values are shown as published.")
                        .foregroundStyle(.secondary)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Food Data Sources")
        .task {
            barcodeSources = BarcodeCatalogue.bundled.map(\.source)
            sources = await ReferenceSearch.catalogue()?.sources ?? []
        }
    }

    /// A barcode file's credit: the database's licence, and its contents'.
    private func barcodeSection(_ source: BarcodeSourceInfo) -> some View {
        Section {
            LabeledContent("Publisher", value: source.publisher)
            LabeledContent("Version", value: source.version)
            if let url = URL(string: source.licenceURL) {
                Link(source.licenceName, destination: url)
            }
            if let name = source.contentsLicenceName, let url = source.contentsLicenceURL.flatMap(URL.init(string:)) {
                Link(name, destination: url)
            }
            Text(source.attribution)
            Text(source.endorsement)
                .foregroundStyle(.secondary)
            if let terms = source.terms {
                Text(terms)
                    .foregroundStyle(.secondary)
            }
            if let url = URL(string: source.homepage) {
                Link("Website", destination: url)
            }
        } header: {
            Text("\(source.name) (Barcodes)")
                .accessibilityIdentifier("food-data-source-\(source.id)")
        }
    }

    /// The Canadian Nutrient File first, then USDA, then CoFID.
    private func ordered(_ sources: [ReferenceSourceInfo]) -> [ReferenceSourceInfo] {
        let order: [ReferenceSource] = [.cnf, .fdc, .cofid]
        return sources.sorted { (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max) }
    }
}

#if os(macOS)
/// Food Data Sources in its own window on the Mac (Help > Food Data
/// Sources).
struct FoodDataSourcesWindow: View {
    var body: some View {
        NavigationStack {
            FoodDataSourcesView()
        }
        .frame(minWidth: 460, idealWidth: 540, minHeight: 480, idealHeight: 640)
    }
}
#endif

#if os(macOS)
/// Help > Food Data Sources. It has no shortcut: Help items conventionally
/// have none (a recorded exception to the shortcut rule).
struct FoodDataSourcesCommands: Commands {
    static let windowID = "food-data-sources"

    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .help) {
            Button("Food Data Sources") { openWindow(id: Self.windowID) }
        }
    }
}
#endif
