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
    /// Set in a scan's review only, which offers more than Show Food for a
    /// food the user already has (see `showExisting`).
    let duplicateActions: DuplicateActions?
    /// New Food's Show Food: closes the form and shows a food the user
    /// already has. The form looks for one only with this set.
    let showExisting: ((Food) -> Void)?
    let onSave: (FoodDraft) -> Void
    /// Whether the form opens with unsaved work in it (Add Food's scan
    /// review), so Cancel asks even before an edit.
    let startsDirty: Bool
    /// The question Cancel asks when there are unsaved changes, and what
    /// else is lost (`guardsUnsavedChanges`).
    let discardTitle: String
    let discardMessage: String?
    /// The food being edited, in Edit Food only: the form then offers Add
    /// Barcode… while the draft has no barcode, and Save says so if the
    /// food was deleted meanwhile. nil in New Food, the scan review and
    /// recipes. The save writes the barcode (`BarcodeFoodStore.keep`): the
    /// draft's `apply(to:)` doesn't.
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
    /// Read from HealthCore's rule when the form opens, then the user's.
    @State private var moreNutrientsShown: Bool
    @FocusState private var focus: FoodFormField?
    /// Add Barcode…'s sheet, presented from outside the form (issue #56).
    @State private var barcodeSheetShown = false
    /// Enter Barcode or Edit Barcode is open.
    @State private var barcodeEntryShown = false
    /// The name of the other food that has the barcode just read, if any.
    @State private var barcodeTakenBy: String?
    @State private var foodDeleted = false
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
        showExisting: ((Food) -> Void)? = nil,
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
        self.showExisting = showExisting
        self.startsDirty = startsDirty
        self.discardTitle = discardTitle
        self.discardMessage = discardMessage
        self.addsBarcodeTo = addsBarcodeTo
        self.onSave = onSave
        _draft = State(initialValue: draft)
        _initialDraft = State(initialValue: draft)
        _moreNutrientsShown = State(initialValue: FoodFormNutrients.opensMore(values: draft.nutrients, flags: flags))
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
                        ValuesToCheckSection(fields: flaggedFields) { show($0, with: proxy) }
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
                        textField("Name", text: $draft.name, prompt: "Required", field: .name, identifier: "food-name")
                        FlagNotes(flags: flags(for: .name), field: .name)
                        // One row, so the note adds and removes nothing in
                        // the form as fields are typed in: a section of its
                        // own took the focus on the Mac (issue #365), and a
                        // new row has hung the iPad (`QuickCaloriesForm`).
                        VStack(alignment: .leading) {
                            textField("Brand", text: $draft.brand, prompt: "Optional", field: .brand, identifier: "food-brand")
                            if let showExisting {
                                ExistingFoodNote(duplicates: duplicates, show: showExisting)
                            }
                        }
                        FlagNotes(flags: flags(for: .brand), field: .brand)
                        notesField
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
                                .stacksIconAtAccessibilitySizes()
                                .accessibilityIdentifier("food-enter-barcode")
                        }
                    }

                    Section {
                        Picker("Values Are", selection: $draft.basisKind) {
                            ForEach(FoodDraft.BasisKind.allCases) { Text($0.title).tag($0) }
                        }
                        .id(FoodFormField.label(.basis))
                        FlagNotes(flags: flags(for: .basis), field: .basis)
                        if draft.basisKind == .serving {
                            textField("Serving Name", text: $draft.servingName, prompt: "1 cup (250 ml)", field: .servingName, identifier: "food-serving-name")
                            numberField("Serving Weight", value: $draft.servingGrams, unit: "g", field: .label(.servingWeight), identifier: "food-serving-grams")
                            numberField("Serving Volume", value: $draft.servingMilliliters, unit: "ml", field: .servingVolume, identifier: "food-serving-milliliters")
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
                            .id(FoodFormField.label(.nutrients))
                        ForEach(FoodFormNutrients.alwaysShown) { nutrientRows($0) }
                        moreNutrients
                    }
                }
                .formStyle(.grouped)
                #if os(iOS)
                // Return, on a keyboard that has one. The Mac keeps Return
                // for Save, and moves between fields with Tab.
                .onSubmit { moveFocus(by: 1, with: proxy) }
                .toolbar { keyboardBar(with: proxy) }
                #endif
                .numberFieldForm(barShown: focus != nil)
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
                        if let addsBarcodeTo, modelContext.liveModel(addsBarcodeTo, as: Food.self) == nil {
                            foodDeleted = true
                            return
                        }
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
            // The name, brand or a value can surface or hide a match, so
            // search again as the draft changes.
            .task(id: checksForDuplicates ? draft : nil) {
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
        .deletedItemAlert(.food, isPresented: $foodDeleted)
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
                .stacksIconAtAccessibilitySizes()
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

    private var checksForDuplicates: Bool { duplicateActions != nil || showExisting != nil }

    private func findDuplicates() async {
        guard checksForDuplicates else { return }
        // Search straight away for the draft the form opens with, then wait for typing
        // to pause. A newer draft cancels this task.
        if searchedForDuplicates {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
        }
        searchedForDuplicates = true
        // New Food says "You already have…", so it needs the same name; a
        // scan's review offers foods that are only possibly the same.
        let description = draft.matchDescription
        duplicates = (try? showExisting == nil
            ? Food.duplicateCandidates(for: description, in: modelContext)
            : Food.alreadyHave(description, in: modelContext)) ?? []
    }

    /// The distinct fields the scan flagged, in form order.
    private var flaggedFields: [LabelField] {
        // Serving Weight is only in the form for a label per serving.
        flags.flaggedFields.filter { $0 != .servingWeight || draft.basisKind == .serving }
    }

    /// Scrolls to a flagged field, opening More Nutrients if it's in there.
    private func show(_ field: LabelField, with proxy: ScrollViewProxy) {
        if case .nutrient(let nutrient) = field, !nutrient.isAlwaysShownInFoodForm {
            moreNutrientsShown = true
        }
        // On the next turn of the run loop, once More Nutrients has its rows.
        Task { @MainActor in
            withAnimation { proxy.scrollTo(FoodFormField.label(field), anchor: .center) }
        }
    }

    #if os(iOS)
    /// The fields the keyboard moves through: the ones on screen, in order.
    /// Other Serving Sizes isn't among them; its fields keep their own Done.
    private var focusOrder: [FoodFormField] {
        var fields: [FoodFormField] = [.name, .brand, .notes]
        if draft.basisKind == .serving {
            fields += [.servingName, .label(.servingWeight), .servingVolume]
        }
        fields += FoodFormNutrients.alwaysShown.map { .label(.nutrient($0)) }
        if moreNutrientsShown {
            fields += FoodFormNutrients.more.map { .label(.nutrient($0)) }
        }
        return fields
    }

    /// The field `offset` places after the focused one, if there is one.
    private func field(offsetBy offset: Int) -> FoodFormField? {
        let order = focusOrder
        guard let index = focus.flatMap(order.firstIndex(of:)), order.indices.contains(index + offset) else { return nil }
        return order[index + offset]
    }

    private func moveFocus(by offset: Int, with proxy: ScrollViewProxy) {
        guard let next = field(offsetBy: offset) else { return }
        // The form makes its rows as they come near the screen, and a row
        // it hasn't made can't take the focus.
        proxy.scrollTo(next)
        focus = next
    }

    /// Previous, Next and Done above the keyboard, while one of the fields
    /// they move through has the focus.
    @ToolbarContentBuilder
    private func keyboardBar(with proxy: ScrollViewProxy) -> some ToolbarContent {
        if focus != nil {
            ToolbarItemGroup(placement: .keyboard) {
                Button("Previous Field", systemImage: "chevron.up") { moveFocus(by: -1, with: proxy) }
                    .disabled(field(offsetBy: -1) == nil)
                    .accessibilityIdentifier("keyboard-previous")
                Button("Next Field", systemImage: "chevron.down") { moveFocus(by: 1, with: proxy) }
                    .disabled(field(offsetBy: 1) == nil)
                    .accessibilityIdentifier("keyboard-next")
                Spacer()
                Button("Done") { focus = nil }
                    .accessibilityIdentifier("keyboard-done")
            }
        }
    }
    #endif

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

    /// A labelled text row, so a filled field still says what it is.
    private func textField(
        _ label: LocalizedStringKey, text: Binding<String>, prompt: LocalizedStringKey, field: FoodFormField, identifier: String
    ) -> some View {
        LabeledContent(label) {
            TextField(label, text: text, prompt: Text(prompt))
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .submitLabel(.next)
                .focused($focus, equals: field)
                .accessibilityIdentifier(identifier)
        }
        .id(field)
    }

    /// Notes, which grows with its text. Return adds a line on iOS.
    private var notesField: some View {
        let field = TextField("Notes", text: $draft.notes, prompt: Text("Optional"), axis: .vertical)
            .labelsHidden()
            .focused($focus, equals: .notes)
            .accessibilityIdentifier("food-notes")
        #if os(macOS)
        return LabeledContent("Notes") {
            field.multilineTextAlignment(.trailing)
        }
        .id(FoodFormField.notes)
        #else
        // The label is above the field, not beside it in a `LabeledContent`:
        // there the field stays one line tall and hides the rest.
        return VStack(alignment: .leading, spacing: 4) {
            Text("Notes")
                // The field says it.
                .accessibilityHidden(true)
            field
        }
        .id(FoodFormField.notes)
        #endif
    }

    /// A number row the keyboard bar reaches.
    private func numberField(
        _ label: LocalizedStringKey, value: Binding<Double?>, unit: String, field: FoodFormField, identifier: String
    ) -> some View {
        LabeledContent(label) {
            HStack {
                NumberField(title: label, value: value, prompt: Text("Optional"), showsDone: false)
                    .focused($focus, equals: field)
                    .accessibilityIdentifier(identifier)
                Text(unit).foregroundStyle(.secondary)
            }
        }
        .id(field)
    }

    /// A number in Other Serving Sizes.
    private func amountField(_ label: LocalizedStringKey, value: Binding<Double?>, unit: String) -> some View {
        LabeledContent(label) {
            HStack {
                NumberField(title: label, value: value, prompt: Text("Optional"))
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }

    /// The nutrients few labels have, closed unless one of them has a value.
    @ViewBuilder
    private var moreNutrients: some View {
        #if os(macOS)
        // The rows follow the group: inside it, a Mac form packs them into
        // one row with no dividers.
        DisclosureGroup(isExpanded: $moreNutrientsShown) {
            EmptyView()
        } label: {
            // Only the small triangle opens a group on the Mac; the rest of
            // the row should too.
            moreNutrientsLabel
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { moreNutrientsShown.toggle() }
        }
        if moreNutrientsShown {
            ForEach(FoodFormNutrients.more) { nutrientRows($0) }
        }
        #else
        DisclosureGroup(isExpanded: $moreNutrientsShown) {
            ForEach(FoodFormNutrients.more) { nutrientRows($0) }
        } label: {
            moreNutrientsLabel
        }
        #endif
    }

    /// Carries the identifier: the group's would replace its rows'.
    private var moreNutrientsLabel: some View {
        Text("More Nutrients")
            .accessibilityIdentifier("food-more-nutrients")
    }

    /// How far a nutrient's name is indented: under the nutrient it's part
    /// of, or under More Nutrients, where that one isn't above it. An iOS
    /// group indents its own rows.
    private func indent(of nutrient: Nutrient) -> CGFloat {
        if nutrient.isAlwaysShownInFoodForm { return CGFloat(nutrient.labelIndent) * 12 }
        #if os(macOS)
        return 12
        #else
        return 0
        #endif
    }

    @ViewBuilder
    private func nutrientRows(_ nutrient: Nutrient) -> some View {
        VStack(alignment: .leading) {
            nutrientField(nutrient)
            // In Energy's own row: it comes and goes as Energy is typed (see
            // the Brand row).
            if nutrient == .energy, draft.nutrients[.energy] == nil {
                Text("Without energy, this food adds nothing to your calories.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("food-energy-caution")
            }
        }
        // Not on a `Group` with an `if` in it: on the Mac, the values to
        // check then didn't scroll to the row.
        .id(FoodFormField.label(.nutrient(nutrient)))
        FlagNotes(flags: flags(for: .nutrient(nutrient)), field: .nutrient(nutrient))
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
                NumberField(title: LocalizedStringKey(nutrient.name), value: binding, prompt: Text(verbatim: ""), showsDone: false)
                    .focused($focus, equals: .label(.nutrient(nutrient)))
                    .accessibilityIdentifier("food-\(nutrient.rawValue)")
                Text(unit).foregroundStyle(.secondary)
            }
        } label: {
            Text(nutrient.name)
                .padding(.leading, indent(of: nutrient))
                // The field gets what's left of the row. Sharing it equally
                // cut "Polyunsaturated Fat" short. At accessibility sizes the
                // field is under the label, which wraps.
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: false)
        }
    }
}

/// A row of the food form: where the keyboard's focus is, and what the form
/// scrolls to.
private enum FoodFormField: Hashable {
    /// A field a scan can flag.
    case label(LabelField)
    case notes
    case servingName
    case servingVolume

    static let name = Self.label(.name)
    static let brand = Self.label(.brand)
}

/// "You already have …", in New Food: the best match among the user's foods,
/// with a button that shows it. Nothing when none matches.
private struct ExistingFoodNote: View {
    let duplicates: [DuplicateFood]
    let show: (Food) -> Void

    /// Every food in the store, to drop a match another window deleted or
    /// merged (`live(among:)`).
    @Query private var foods: [Food]

    var body: some View {
        if let food = duplicates.live(among: foods).first?.food {
            VStack(alignment: .leading, spacing: 4) {
                Text(message(for: food))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("new-food-duplicate")
                Button("Show Food") { show(food) }
                    #if os(macOS)
                    // Borderless is grey there, like the message above it.
                    .buttonStyle(.link)
                    #else
                    .buttonStyle(.borderless)
                    #endif
                    .accessibilityLabel(Text("Show Food: \(food.name)"))
                    .accessibilityIdentifier("duplicate-show-\(food.name)")
            }
            .font(.callout)
        }
    }

    private func message(for food: Food) -> LocalizedStringKey {
        if let brand = food.brand {
            "You already have \(food.name) (\(brand))."
        } else {
            "You already have \(food.name)."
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
    var title: String {
        switch self {
        case .name: String(localized: "Name")
        case .brand: String(localized: "Brand")
        case .basis: String(localized: "Values Are")
        case .servingWeight: String(localized: "Serving Weight")
        case .nutrients: String(localized: "Nutrition")
        case .nutrient(let nutrient): String(localized: String.LocalizationValue(nutrient.name))
        }
    }
}

/// The scan's photos as one row, on iPhone: opens them in Quick Look.
private struct ScanPhotosRow: View {
    let photos: ScanPhotos
    let show: () -> Void

    private var images: [CGImage] { [photos.panel, photos.front].compactMap { $0 } }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: show) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading) {
                    HStack { thumbnails }
                    HStack { title }
                }
            } else {
                HStack {
                    thumbnails
                    title
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Show the scan photos"))
        .accessibilityIdentifier("scan-photos-row")
    }

    private var thumbnails: some View {
        ForEach(images.indices, id: \.self) { index in
            Image(decorative: images[index], scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(.rect(cornerRadius: 6))
        }
    }

    @ViewBuilder
    private var title: some View {
        Text("Compare with Photos")
        Spacer()
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
    }
}

/// Explains why a field was flagged, under the field and naming it: "Brand:
/// The scan wasn’t sure about this value."
private struct FlagNotes: View {
    let flags: [LabelFlag]
    let field: LabelField

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        if !flags.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(flags, id: \.self) { flag in
                    Label {
                        Text(message(of: flag))
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .stacksIconAtAccessibilitySizes()
            .font(.callout)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Check this value: \(flags.map(message(of:)).joined(separator: " "))"))
            .accessibilityIdentifier("flag-\(field.key)")
        }
    }

    private func message(of flag: LabelFlag) -> String {
        String(localized: "\(field.title): \(flag.message(energyUnit: energyUnit))")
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
