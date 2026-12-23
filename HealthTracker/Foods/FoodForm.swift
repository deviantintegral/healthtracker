import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Add or edit a food. Edits a draft; `onSave` receives it on Save.
///
/// After a label scan, the form also shows the fields the checks flagged,
/// the scan's photos for comparison, why the scan didn't fill the form in,
/// if it didn't, and existing foods that are probably the same product.
struct FoodForm: View {
    let title: String
    let flags: [LabelFlag]
    let photos: ScanPhotos?
    let notice: ScanNotice?
    /// Only the scan review checks for duplicates; New Food and Edit Food
    /// pass `nil`.
    let duplicateActions: DuplicateActions?
    let onSave: (FoodDraft) -> Void
    /// Whether the form opens with unsaved work in it (Add Food's scan
    /// review), so Cancel asks even before an edit.
    let startsDirty: Bool
    /// The question Cancel asks when there are unsaved changes, and what
    /// else is lost (`guardsUnsavedChanges`).
    let discardTitle: String
    let discardMessage: String?
    /// The food being edited, in Edit Food only: the form then offers Add
    /// Barcode… while the draft has no barcode. nil in New Food, the scan
    /// review and recipes. The save writes the barcode
    /// (`BarcodeFoodStore.keep`): the draft's `apply(to:)` doesn't.
    let addsBarcodeTo: PersistentIdentifier?

    @State private var draft: FoodDraft
    /// What the form opened with: it has unsaved changes once `draft`
    /// differs.
    @State private var initialDraft: FoodDraft
    @State private var photosShown = false
    /// What the compact photo row asks Quick Look to show.
    @State private var photoRequest: PhotoPreviewRequest?
    @State private var duplicates: [DuplicateFood] = []
    @State private var searchedForDuplicates = false
    /// Add Barcode…'s sheet, presented from outside the form (issue #56).
    @State private var barcodeSheetShown = false
    /// Enter Barcode or Edit Barcode is open.
    @State private var barcodeEntryShown = false
    /// The name of the other food that has the barcode just read, if any.
    @State private var barcodeTakenBy: String?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    init(
        title: String,
        draft: FoodDraft = FoodDraft(),
        flags: [LabelFlag] = [],
        photos: ScanPhotos? = nil,
        notice: ScanNotice? = nil,
        duplicateActions: DuplicateActions? = nil,
        startsDirty: Bool = false,
        discardTitle: String = String(localized: "Discard this new food?"),
        discardMessage: String? = nil,
        addsBarcodeTo: PersistentIdentifier? = nil,
        onSave: @escaping (FoodDraft) -> Void
    ) {
        self.title = title
        self.flags = flags
        self.photos = photos
        self.notice = notice
        self.duplicateActions = duplicateActions
        self.startsDirty = startsDirty
        self.discardTitle = discardTitle
        self.discardMessage = discardMessage
        self.addsBarcodeTo = addsBarcodeTo
        self.onSave = onSave
        _draft = State(initialValue: draft)
        _initialDraft = State(initialValue: draft)
        // Show the photos straight away when the form has to be filled in
        // from them.
        _photosShown = State(initialValue: notice != nil && photos?.isEmpty == false)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    // Absent unless a scan's checks flagged something.
                    if !flaggedFields.isEmpty {
                        ValuesToCheckSection(fields: flaggedFields) { field in
                            withAnimation { proxy.scrollTo(field, anchor: .center) }
                        }
                    }

                    // Always in a scan's review: the section decides what
                    // to show when nothing matches (issue #365).
                    if let duplicateActions {
                        PossibleDuplicateSection(duplicates: duplicates, draft: draft, actions: duplicateActions) { dismiss() }
                    }

                    if let notice {
                        ScanNoticeSection(notice: notice)
                    }

                    Section {
                        TextField("Name", text: $draft.name)
                            .accessibilityIdentifier("food-name")
                            .id(LabelField.name)
                        FlagNotes(flags: flags(for: .name), field: .name)
                        TextField("Brand", text: $draft.brand)
                            .id(LabelField.brand)
                        FlagNotes(flags: flags(for: .brand), field: .brand)
                        TextField("Notes", text: $draft.notes, axis: .vertical)
                        Toggle("Favourite", isOn: $draft.isFavorite)
                            .accessibilityIdentifier("food-form-favorite")
                    }

                    if let referenceID = draft.referenceID {
                        ReferenceSourceSection(referenceID: referenceID)
                    }

                    if let barcode = draft.barcode.flatMap({ GTIN($0) }) {
                        // A scan's review can correct a misread barcode, or
                        // drop one read from the wrong thing in a photo; a
                        // saved food's stays.
                        BarcodeSourceSection(
                            barcode: barcode,
                            name: draft.name,
                            valuesAreFromLabel: duplicateActions != nil,
                            takenBy: barcodeTakenBy,
                            onEdit: canChangeBarcode ? { barcodeEntryShown = true } : nil,
                            onRemove: canChangeBarcode ? {
                                draft.barcode = nil
                                barcodeTakenBy = nil
                            } : nil
                        )
                    } else if addsBarcodeTo != nil {
                        addBarcodeSection
                    } else if duplicateActions != nil {
                        // A scan whose photos showed no barcode.
                        Section {
                            Button("Enter Barcode…", systemImage: "barcode") { barcodeEntryShown = true }
                                .accessibilityIdentifier("food-enter-barcode")
                        }
                    }

                    Section {
                        Picker("Values Are", selection: $draft.basisKind) {
                            ForEach(FoodDraft.BasisKind.allCases) { Text($0.title).tag($0) }
                        }
                        .id(LabelField.basis)
                        FlagNotes(flags: flags(for: .basis), field: .basis)
                        if draft.basisKind == .serving {
                            TextField("Serving Name", text: $draft.servingName)
                            amountField("Serving Weight", value: $draft.servingGrams, unit: "g", identifier: "food-serving-grams")
                                .id(LabelField.servingWeight)
                            amountField("Serving Volume", value: $draft.servingMilliliters, unit: "ml")
                            FlagNotes(flags: flags(for: .servingWeight), field: .servingWeight)
                        }
                    } header: {
                        Text("Label")
                    } footer: {
                        Text("Enter values exactly as the label states them. Add the serving weight to log this food in grams.")
                    }

                    servingSizesSection

                    Section("Nutrition \(basisDescription)") {
                        #if os(iOS)
                        // Beside the form on iPad and Mac the photos stay in
                        // their column; here they'd cover it.
                        if horizontalSizeClass == .compact, !photosShown, let photos, !photos.isEmpty {
                            ScanPhotosRow(photos: photos) {
                                photoRequest = .scan(front: photos.front, panel: photos.panel, initial: photos.panel == nil ? .front : .panel)
                            }
                        }
                        #endif
                        FlagNotes(flags: flags(for: .nutrients), field: .nutrients)
                            .id(LabelField.nutrients)
                        ForEach(Nutrient.allCases) { nutrient in
                            nutrientField(nutrient)
                                .id(LabelField.nutrient(nutrient))
                            FlagNotes(flags: flags(for: .nutrient(nutrient)), field: .nutrient(nutrient))
                        }
                    }
                }
                .formStyle(.grouped)
                .numberFieldForm()
                // ScrollingTests finds the form's list by this, under the sheet's
                // bar: its rows load lazily, so no row identifies it once scrolled.
                .accessibilityIdentifier("food-form")
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton()
                }
                if let photos, !photos.isEmpty {
                    ToolbarItem {
                        Button(photosShown ? "Hide Photos" : "Show Photos", systemImage: "photo.on.rectangle") {
                            photosShown.toggle()
                        }
                        #if os(iOS)
                        // A title on iPhone too, not an unlabelled icon.
                        .labelStyle(.titleAndIcon)
                        #endif
                        .accessibilityIdentifier("scan-photos")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(!draft.isValid)
                    .accessibilityIdentifier("food-save")
                }
            }
            .scanPhotos(photos, isPresented: $photosShown)
            // The compact photo row's Quick Look. The sheet and the inspector
            // present their own, from inside themselves.
            .photoPreview($photoRequest)
            // The Photos toolbar button sets `photosShown`; see `observes(_:)`.
            .observes(photosShown)
            // Correcting a misread name, brand or value can surface or hide
            // a match, so search again as the draft changes.
            .task(id: duplicateActions == nil ? nil : draft) {
                await findDuplicates()
            }
        }
        .guardsUnsavedChanges(startsDirty || draft != initialDraft, title: discardTitle, message: discardMessage)
        // One presenter, outside the form (issue #56). Read in the body, so
        // the row re-renders it when it sets this (issue #34).
        .sheet(isPresented: $barcodeSheetShown) {
            ScanFoodSheet(reads: .inBackground, onBarcode: useBarcode)
        }
        .observes(barcodeSheetShown)
        .barcodeEntry(
            isPresented: $barcodeEntryShown, editing: draft.barcode.flatMap { GTIN($0) }, afterClosing: false, onUse: useBarcode)
        .observes(barcodeEntryShown)
        #if os(macOS)
        // The sheet adds its title bar to this height. The minimum leaves
        // room for it in the default 960×640 window; the form scrolls.
        // The photos' column is added to the form's width, never taken from
        // it.
        .frame(
            minWidth: ScanPhotosView.sheetWidth(form: 460, showsPhotos: showsPhotos),
            idealWidth: ScanPhotosView.sheetWidth(form: 500, showsPhotos: showsPhotos),
            minHeight: 480, idealHeight: 680)
        #endif
    }

    #if os(macOS)
    private var showsPhotos: Bool { photosShown && photos?.isEmpty == false }
    #endif

    /// A scan's review can correct or drop a barcode, and so can Edit Food
    /// for a barcode added in this edit; a saved food's stays.
    private var canChangeBarcode: Bool {
        duplicateActions != nil || (addsBarcodeTo != nil && (initialDraft.barcode ?? "").isEmpty)
    }

    /// Edit Food of a food with no barcode: the row that reads one, and why
    /// a barcode was refused.
    private var addBarcodeSection: some View {
        Section {
            Button("Add Barcode…", systemImage: "barcode.viewfinder") { barcodeSheetShown = true }
                .accessibilityIdentifier("food-add-barcode")
            if let barcodeTakenBy {
                BarcodeTakenLabel(name: barcodeTakenBy)
            }
        }
    }

    /// A barcode was read, typed or corrected. In Edit Food, one another food
    /// has is refused, with its name; otherwise the draft takes it, and Save
    /// keeps it. A scan's review takes it either way, and searches the
    /// user's foods again: Possible Duplicate then lists the food that has
    /// it, and saving a new food leaves it there.
    private func useBarcode(_ gtin: GTIN) {
        if duplicateActions == nil, let other = BarcodeFoodStore.existingFood(for: gtin, in: modelContext), other.persistentModelID != addsBarcodeTo {
            barcodeTakenBy = other.name
        } else {
            barcodeTakenBy = nil
            draft.barcode = gtin.digits
        }
    }

    private func findDuplicates() async {
        guard duplicateActions != nil else { return }
        // Search straight away for the scanned draft, then wait for typing
        // to pause. A newer draft cancels this task.
        if searchedForDuplicates {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
        }
        searchedForDuplicates = true
        duplicates = (try? Food.duplicateCandidates(for: draft.matchDescription, in: modelContext)) ?? []
    }

    /// The distinct fields the scan flagged, in form order.
    private var flaggedFields: [LabelField] {
        // Serving Weight is only in the form for a label per serving.
        flags.flaggedFields.filter { $0 != .servingWeight || draft.basisKind == .serving }
    }

    private func flags(for field: LabelField) -> [LabelFlag] {
        flags.filter { $0.field == field }
    }

    private var basisDescription: String {
        switch draft.basisKind {
        case .serving: String(localized: "per \(draft.servingName.trimmed)")
        case .per100Grams: String(localized: "per 100 g")
        case .per100Milliliters: String(localized: "per 100 ml")
        }
    }

    private var servingSizesSection: some View {
        Section {
            // Index identity keeps focus while the name is being typed.
            ForEach(draft.servingSizes.indices, id: \.self) { index in
                VStack {
                    TextField("Name", text: $draft.servingSizes[index].name)
                    amountField("Weight", value: $draft.servingSizes[index].grams, unit: "g")
                    amountField("Volume", value: $draft.servingSizes[index].milliliters, unit: "ml")
                    Toggle("Package", isOn: packageBinding(at: index))
                        .accessibilityIdentifier("food-serving-package-\(index)")
                }
            }
            .onDelete { draft.servingSizes.remove(atOffsets: $0) }
            Button("Add Serving Size") {
                draft.servingSizes.append(ServingSize(name: ""))
            }
            .accessibilityIdentifier("food-add-serving-size")
        } header: {
            Text("Other Serving Sizes")
        } footer: {
            Text("For example “1 cup” weighing 80 g. Per-100 ml foods need the volume.")
        }
    }

    /// Marks one serving size as the package: turning it on clears the
    /// others, so a food has at most one.
    private func packageBinding(at index: Int) -> Binding<Bool> {
        Binding(
            get: { draft.servingSizes.indices.contains(index) && draft.servingSizes[index].kind == .package },
            set: { isOn in
                guard draft.servingSizes.indices.contains(index) else { return }
                if isOn {
                    for other in draft.servingSizes.indices where draft.servingSizes[other].kind == .package {
                        draft.servingSizes[other].kind = nil
                    }
                    draft.servingSizes[index].kind = .package
                } else {
                    draft.servingSizes[index].kind = nil
                }
            }
        )
    }

    private func amountField(_ label: LocalizedStringKey, value: Binding<Double?>, unit: String, identifier: String = "") -> some View {
        LabeledContent(label) {
            HStack {
                NumberField(title: label, value: value)
                    .accessibilityIdentifier(identifier)
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }

    private func nutrientField(_ nutrient: Nutrient) -> some View {
        let isEnergy = nutrient == .energy
        let unit = isEnergy ? energyUnit.rawValue : nutrient.unit.symbol
        let binding = Binding<Double?>(
            get: {
                guard let value = draft.nutrients[nutrient] else { return nil }
                return isEnergy ? energyUnit.value(fromKilocalories: value) : value
            },
            set: { newValue in
                draft.nutrients[nutrient] = newValue.map { isEnergy ? energyUnit.kilocalories(from: $0) : $0 }
            }
        )
        return LabeledContent {
            HStack {
                NumberField(title: LocalizedStringKey(nutrient.name), value: binding)
                    .accessibilityIdentifier("food-\(nutrient.rawValue)")
                Text(unit).foregroundStyle(.secondary)
            }
        } label: {
            Text(nutrient.name)
                .padding(.leading, CGFloat(nutrient.labelIndent) * 12)
        }
    }
}

extension View {
    /// Shows the scan's photos beside the form while `isPresented`. Tapping a
    /// photo shows it full size in Quick Look.
    ///
    /// iPad in regular width uses an inspector column, and iPhone (and
    /// compact iPad) a sheet. Never an inspector there, even an unshown one:
    /// it hosts the form in a container the navigation bar can't follow,
    /// so the large title collapsed on scrolling and didn't come back (see
    /// `inspectorColumn`). With no photos (New Food, Edit Food) nothing is
    /// added. On macOS, an inspector inside a sheet's navigation stack drops
    /// the title bar's safe area from the form, so the form opens with its
    /// first row under the title bar. A plain column keeps the form's safe
    /// area.
    func scanPhotos(_ photos: ScanPhotos?, isPresented: Binding<Bool>) -> some View {
        modifier(ScanPhotosModifier(photos: photos, isPresented: isPresented))
    }
}

private struct ScanPhotosModifier: ViewModifier {
    let photos: ScanPhotos?
    @Binding var isPresented: Bool
    @State private var preview: PhotoPreviewRequest?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private var hasPhotos: Bool { photos?.isEmpty == false }

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(macOS)
        HStack(spacing: 0) {
            content
            if let photos, isPresented {
                Divider()
                ScanPhotosView(photos: photos, show: show)
                    .frame(width: ScanPhotosView.columnWidth)
            }
        }
        .photoPreview($preview)
        #else
        if horizontalSizeClass == .regular {
            content
                .inspectorColumn(isAvailable: hasPhotos, isPresented: $isPresented) {
                    if let photos {
                        ScanPhotosView(photos: photos, show: show)
                            .inspectorColumnWidth(min: 240, ideal: 320)
                    }
                }
                .photoPreview($preview)
        } else {
            content
                .sheet(isPresented: $isPresented) {
                    if let photos {
                        ScanPhotosView(photos: photos, show: show)
                            // Half height leaves the form usable beside
                            // the photos, as the inspector does on iPad.
                            .presentationDetents([.medium, .large])
                            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                            // Presented from the sheet: the form under it
                            // can't present Quick Look while the sheet is up.
                            .photoPreview($preview)
                    }
                }
        }
        #endif
    }

    private func show(_ photo: PhotoPreviewRequest.ScanPhoto) {
        guard let photos else { return }
        preview = .scan(front: photos.front, panel: photos.panel, initial: photo)
    }
}

/// "N values to check", first in a scanned food's review: a row for each
/// flagged field that scrolls the form to it (`select`).
private struct ValuesToCheckSection: View {
    let fields: [LabelField]
    let select: (LabelField) -> Void

    var body: some View {
        Section {
            ForEach(fields, id: \.key) { field in
                Button {
                    select(field)
                } label: {
                    Label {
                        Text(field.title)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                .accessibilityIdentifier("values-to-check-\(field.key)")
                .accessibilityHint(Text("Scrolls to this value"))
            }
        } header: {
            Text("^[\(fields.count) value](inflect: true) to check")
                .accessibilityIdentifier("values-to-check")
        }
    }
}

private extension LabelField {
    /// The name the form shows for this field.
    var title: LocalizedStringKey {
        switch self {
        case .name: "Name"
        case .brand: "Brand"
        case .basis: "Values Are"
        case .servingWeight: "Serving Weight"
        case .nutrients: "Nutrition"
        case .nutrient(let nutrient): LocalizedStringKey(nutrient.name)
        }
    }
}

/// The scan's photos as one row, on iPhone: opens them in Quick Look.
private struct ScanPhotosRow: View {
    let photos: ScanPhotos
    let show: () -> Void

    private var images: [CGImage] { [photos.panel, photos.front].compactMap { $0 } }

    var body: some View {
        Button(action: show) {
            HStack {
                ForEach(images.indices, id: \.self) { index in
                    Image(decorative: images[index], scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(.rect(cornerRadius: 6))
                }
                Text("Compare with Photos")
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Show the scan photos"))
        .accessibilityIdentifier("scan-photos-row")
    }
}

/// Explains why a field was flagged, under the field.
private struct FlagNotes: View {
    let flags: [LabelFlag]
    let field: LabelField

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        if !flags.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(flags, id: \.self) { flag in
                    Label {
                        Text(flag.message(energyUnit: energyUnit))
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Check this value: \(flags.map { $0.message(energyUnit: energyUnit) }.joined(separator: " "))"))
            .accessibilityIdentifier("flag-\(field.key)")
        }
    }
}

/// Why the scan didn't fill the form in.
private struct ScanNoticeSection: View {
    let notice: ScanNotice
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            Label {
                Text(notice.message)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
            }
            .accessibilityIdentifier("scan-notice")
            #if os(iOS)
            if notice.canOpenSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("Open Settings") { openURL(url) }
            }
            #endif
        }
    }
}

/// The scan's photos, for comparing against the form. Each is a button that
/// opens it full size (`show`).
struct ScanPhotosView: View {
    let photos: ScanPhotos
    let show: (PhotoPreviewRequest.ScanPhoto) -> Void

    #if os(macOS)
    /// The column beside a form.
    static let columnWidth: CGFloat = 320

    /// A sheet's width for a form this wide, with the photos beside it (and
    /// the divider between them) while they show.
    static func sheetWidth(form: CGFloat, showsPhotos: Bool) -> CGFloat {
        showsPhotos ? form + 1 + columnWidth : form
    }
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                photo(photos.panel, title: "Nutrition Panel", which: .panel)
                photo(photos.front, title: "Front", which: .front)
            }
            .padding()
        }
        .accessibilityIdentifier("scan-photos-view")
    }

    @ViewBuilder
    private func photo(_ image: CGImage?, title: LocalizedStringKey, which: PhotoPreviewRequest.ScanPhoto) -> some View {
        if let image {
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Button {
                    show(which)
                } label: {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(which == .front ? Text("Show the front photo") : Text("Show the nutrition panel photo"))
                .accessibilityIdentifier(which == .front ? "scan-photo-front" : "scan-photo-panel")
            }
        }
    }
}

#Preview {
    FoodForm(title: "New Food") { _ in }
}
