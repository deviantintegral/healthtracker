import HealthCore
import HealthStore
import LabelScanning
import PhotosUI
import SwiftData
import SwiftUI
#if os(iOS)
import AVFoundation
import VisionKit
#endif

/// Scan Food: adds a packaged food, barcode first. When the user already
/// has the food, the food is ready at once. A bundled product shows its
/// nutrition with an editable name and brand (Product Found) before Save;
/// a photo of the Nutrition Facts panel checks it in the background, and
/// one of the front is kept on the food. No Barcode, or an unknown barcode,
/// goes on to the front and panel photos, which are read in the background
/// or right away, as the presenter chooses (`reads`).
///
/// iOS scans the barcode with the live camera scanner and guides the user
/// through the two photos: the sheet moves to the panel by itself once the
/// front photo is set, and the camera opens by itself when it's allowed. The
/// Mac reads the barcode from a camera or from a photo of the product
/// (opened, dropped or pasted), and shows both photo slots at once.
/// Dropped, pasted or initial photos are checked for a barcode first.
///
/// A photo the barcode was read from, or that was chosen for its barcode, is
/// never kept: a barcode is rarely on the front. Only photos added for a
/// slot, or dropped without a barcode, are the scan's photos. A misread or
/// unread barcode can be typed (`barcodeEntry`), and is looked up again.
struct ScanFoodSheet: View {
    /// What the photo step's Read Label does. Each presenter chooses: there
    /// is no default.
    enum ReadLabel {
        /// Reads the label now, for review in this sheet (Add Food, which
        /// is waiting for a food). The early work starts on the photo step.
        case now
        /// Queues the photos as a scan that waits in To Review, and closes
        /// the sheet (Foods).
        case inBackground
    }

    let reads: ReadLabel
    /// Photos to start with, for example dropped on the Foods window. They're
    /// checked for a barcode first, as photos added at the barcode step are.
    var initialImages: [CGImage] = []
    /// The presenting window's undo manager, which records the save. A
    /// sheet's own may not be its window's on macOS.
    var undoManager: UndoManager?
    /// Called with the food the scan ends with: the user's own food a
    /// barcode found, a saved bundled product, or (reading now) the review's
    /// new or existing food.
    var onChoose: ((Food) -> Void)?
    /// Called instead of `onChoose` with the user's own food a barcode
    /// found, which has nothing more to scan. The presenter may open the
    /// food's detail rather than choose it; nil falls back to `onChoose`.
    var onFindExisting: ((Food) -> Void)?
    /// Called with the queued scan's ID, in `inBackground` mode, just before
    /// the sheet closes.
    var onQueue: ((PersistentIdentifier) -> Void)?
    /// Barcode only: for Edit Food's Add Barcode…. The sheet reads one
    /// barcode, hands it over and closes; it never looks up, saves or queues
    /// anything. `reads` is unused then (pass `.inBackground`). It shares the
    /// barcode step with Scan Food, so the sheet keeps its one set of
    /// presenters (issue #56).
    var onBarcode: ((GTIN) -> Void)?

    private enum Step: Equatable {
        /// Waiting for a barcode.
        case barcode
        /// A bundled product: its panel photo checks it.
        case found(BarcodeProduct)
        /// The front and panel photos, with the scanned barcode if any (nil
        /// after No Barcode).
        case photos(GTIN?)
    }

    @State private var step = Step.barcode
    @State private var photos = ScanPhotos()
    /// The scan, when reading now: started on entering the photo step so the
    /// model is prewarmed and each photo is read as it's added (plan 56).
    /// Read Label hands it to the review. Cancel cancels it, and so does
    /// closing the sheet, which releases it.
    @State private var preparedScan: PreparedLabelScan?
    @State private var reviewing = false
    /// A photo added at the barcode step had no barcode, so it moved on to
    /// the photo step.
    @State private var noBarcodeFound = false
    /// Enter Barcode or Edit Barcode is open.
    @State private var barcodeEntryShown = false
    @State private var pickerItem: PhotosPickerItem?
    /// The barcode file a found product came from.
    @State private var foundSource: BarcodeSourceInfo?
    /// The found step's Name and Brand fields, pre-filled with the product's
    /// (re-cased) and saved as typed. A blank brand saves no brand.
    @State private var foundName = ""
    @State private var foundBrand = ""
    /// The user's foods that probably are the found product (Use Existing),
    /// for the edited name and brand.
    @State private var foundMatches: [DuplicateFood] = []
    @State private var searchedForMatches = false
    /// Counts barcode reads, which play the success haptic.
    @State private var barcodeReads = 0
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    #if os(iOS)
    /// The photo step's guided shots.
    private enum PhotoStep { case front, panel }
    @State private var photoStep = PhotoStep.front
    /// The slot the Photos picker was opened for; nil is the barcode step.
    @State private var pickerSlot: ScanSlot?
    /// The slot the camera fills while it's open.
    @State private var cameraSlot: ScanSlot?
    /// The camera's photo and slot, held until the camera has finished
    /// closing.
    @State private var capturedPhoto: CGImage?
    @State private var capturedSlot: ScanSlot?
    #else
    /// The slot the file panel, Photos picker or camera was opened for; nil
    /// is the barcode step.
    @State private var target: ScanSlot?
    @State private var fileImporterShown = false
    @State private var photosPickerShown = false
    @State private var cameraShown = false
    /// The camera's photo or barcode, held until the camera has finished
    /// closing (issue #56).
    @State private var capturedPhoto: CGImage?
    @State private var scannedBarcode: GTIN?
    /// The Mac's last file or Photos item for the barcode step that couldn't
    /// be read.
    @State private var barcodeUnreadable = false
    /// Slots whose last file or Photos item couldn't be read.
    @State private var unreadable: Set<ScanSlot> = []
    /// The Photos item each slot is still loading. A newer choice, Remove or
    /// Swap drops it, so a slow load can't overwrite a later photo.
    @State private var photosLoads: [ScanSlot: UUID] = [:]
    @State private var canTakePhoto = LabelScanService.isStubbed && StubCamera.hasCamera
    #endif

    var body: some View {
        if reviewing {
            // The photo step prepared the scan when it appeared.
            ScanReviewSheet(
                photos: photos,
                preparedScan: preparedScan ?? LabelScanService.prepareScan(),
                barcode: barcode,
                undoManager: undoManager,
                onChoose: onChoose
            )
        } else {
            scanner
        }
    }

    private var scanner: some View {
        NavigationStack {
            Form {
                switch step {
                case .barcode:
                    barcodeStep
                case .found(let product):
                    foundStep(product)
                case .photos:
                    photosStep
                }
            }
            .formStyle(.grouped)
            // UI tests scroll the form by this: its rows load lazily.
            .accessibilityIdentifier("scan-food-form")
            // Correcting the name or brand can surface or hide a match, so
            // search again as they change.
            .task(id: foundSearch) { await findMatches() }
            #if os(macOS)
            .importsImages { images in Task { await add(images) } }
            #endif
            .navigationTitle(title)
            .toolbar { toolbar }
            // On the form, not the live scanner, which has gone by the time
            // the found step shows.
            .sensoryFeedback(.success, trigger: barcodeReads)
        }
        // Every way a slot changes (camera, Photos, files, drop, paste,
        // Retake, Replace, Remove, Swap) changes a photo's identity.
        .onChange(of: photoIdentities) {
            if let preparedScan {
                LabelScanService.update(preparedScan, with: photos)
            }
        }
        // Its button is in the form; see `observes(_:)`.
        .barcodeEntry(isPresented: $barcodeEntryShown, editing: barcode, afterClosing: true, onUse: found)
        .observes(barcodeEntryShown)
        #if os(iOS)
        // Once the front photo is set, by the camera, Photos or a file, the
        // sheet moves on to the panel. Retake brings it back.
        .onChange(of: photos.front.map { ObjectIdentifier($0) }) { _, front in
            if front != nil { photoStep = .panel }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            pickerItem = nil
            let slot = pickerSlot
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self), let image = ImageImport.image(from: data) else { return }
                if let slot { photos[slot] = image } else { await readBarcode(in: image) }
            }
        }
        .task {
            if !initialImages.isEmpty { await add(initialImages) }
        }
        // One presenter, outside the form (issue #56). Inside, every row of
        // a section got its own camera cover, and taking a photo removed the
        // rows that presented it while it was closing, which could dismiss
        // this sheet and the one under it. The photo is added only once the
        // camera has gone, so the form doesn't change under a presentation.
        .fullScreenCover(isPresented: cameraCoverShown, onDismiss: addCapturedPhoto) {
            camera
        }
        #else
        // One file panel, Photos picker and camera for the barcode step and
        // the slots, outside the form (the issue #56 rule). Each serves what
        // opened it, `target`.
        .fileImporter(isPresented: $fileImporterShown, allowedContentTypes: [.image]) { result in
            let slot = target
            guard case .success(let url) = result else { return }
            let image = ImageImport.image(contentsOf: url)
            if let slot { set(image, in: slot) } else { addBarcodePhoto(image) }
        }
        .photosPicker(isPresented: $photosPickerShown, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            pickerItem = nil
            let slot = target
            let load = UUID()
            if let slot { photosLoads[slot] = load }
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                let image = data.flatMap(ImageImport.image(from:))
                if let slot {
                    guard photosLoads[slot] == load else { return }
                    photosLoads[slot] = nil
                    set(image, in: slot)
                } else {
                    addBarcodePhoto(image)
                }
            }
        }
        .sheet(isPresented: $cameraShown, onDismiss: useCameraResult) {
            camera
        }
        // Read in the body, so the buttons re-render the presenters when
        // they set them (issue #34).
        .observes(cameraShown)
        .observes(fileImporterShown)
        .observes(photosPickerShown)
        .task {
            if !LabelScanService.isStubbed {
                canTakePhoto = MacCamera.hasCamera
            }
            if !initialImages.isEmpty {
                await add(initialImages)
            }
        }
        .frame(minWidth: 460, minHeight: 520)
        #endif
    }

    private var title: LocalizedStringKey {
        switch step {
        case .barcode: onBarcode == nil ? "Scan Food" : "Add Barcode"
        case .found: "Product Found"
        case .photos: "Scan Label"
        }
    }

    /// The barcode this step has: the found product's, or the one the photos
    /// go with (nil after No Barcode).
    private var barcode: GTIN? {
        switch step {
        case .barcode: nil
        case .found(let product): product.gtin
        case .photos(let gtin): gtin
        }
    }

    /// Which photo is in each slot, to notice any change.
    private var photoIdentities: [ObjectIdentifier?] {
        [photos.front.map { ObjectIdentifier($0) }, photos.panel.map { ObjectIdentifier($0) }]
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") {
                preparedScan?.cancel()
                dismiss()
            }
            .accessibilityIdentifier("capture-cancel")
        }
        switch step {
        case .barcode:
            // Adding a barcode has no photos to move on to.
            if onBarcode == nil {
                ToolbarItem(placement: .confirmationAction) {
                    // For products with no barcode, or one that won't scan.
                    // Not the default action: a scan moves on by itself.
                    Button("No Barcode") { showPhotos(barcode: nil) }
                        .accessibilityIdentifier("scan-skip")
                }
            }
        case .found(let product):
            // Saves the food, and with a panel photo also queues its check.
            // Not while the name is blank, as the food form's Save.
            ToolbarItem(placement: .confirmationAction) {
                if photos.panel == nil {
                    Button("Save") { save(product, checking: false) }
                        .keyboardShortcut(.defaultAction)
                        .disabled(foundName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("barcode-save")
                } else {
                    Button("Save and Check Label") { save(product, checking: true) }
                        .keyboardShortcut(.defaultAction)
                        .disabled(foundName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("barcode-check-label")
                }
            }
        case .photos:
            ToolbarItem(placement: .confirmationAction) {
                readLabelButton
            }
        }
    }

    // MARK: Barcode and found steps

    @ViewBuilder
    private var barcodeStep: some View {
        if LabelScanService.isStubbed {
            // UI tests can't point a camera at a package.
            Section {
                Button("Use Sample Barcode") { found(UITestSeed.sampleBarcode) }
                    .accessibilityIdentifier("barcode-use-sample")
                Button("Use Unknown Barcode") { found(UITestSeed.unknownBarcode) }
                    .accessibilityIdentifier("barcode-use-unknown")
            }
        }
        #if os(iOS)
        // Paused while the digits are typed, so a barcode in view can't move
        // the sheet on under the entry sheet.
        BarcodeScannerSection(isPaused: barcodeEntryShown, onFound: found)
        Section {
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("Choose Photo of Barcode", systemImage: "photo.on.rectangle")
            }
            .simultaneousGesture(TapGesture().onEnded { pickerSlot = nil })
            .accessibilityIdentifier("barcode-library")
            enterBarcodeButton
        } footer: {
            // Adding a barcode has no No Barcode to choose.
            if onBarcode == nil {
                Text("Barcode won’t scan? Enter its digits, or choose No Barcode to take photos of the label instead.")
            }
        }
        if noBarcodeFound {
            // A photo with no barcode in it, in Add Barcode (Scan Food
            // moves on to the photo step instead).
            Section {
                Label("No barcode was found in that photo.", systemImage: "barcode.viewfinder")
                    .accessibilityIdentifier("barcode-not-found")
            }
        }
        #else
        Section {
            // One sentence on what to do; the other ways to add a photo go
            // in the footer (issue #210, rule 7 in docs/ui-text.md).
            Text(canTakePhoto
                ? "Scan the barcode with a camera or your iPhone, or add a photo of the product that shows its barcode."
                : "Add a photo of the product that shows its barcode.")
                .foregroundStyle(.secondary)
            // One row when the buttons fit, else one each, so no title
            // truncates in a narrow sheet.
            ViewThatFits(in: .horizontal) {
                HStack { barcodeSourceButtons }
                VStack(alignment: .leading) { barcodeSourceButtons }
            }
            enterBarcodeButton
            if barcodeUnreadable {
                Label("This file isn’t a photo HealthTracker can read.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("barcode-message")
            }
            if noBarcodeFound {
                // A photo with no barcode in it, in Add Barcode (Scan Food
                // moves on to the photo step instead).
                Label("No barcode was found in that photo.", systemImage: "barcode.viewfinder")
                    .accessibilityIdentifier("barcode-not-found")
            }
        } footer: {
            barcodeFooter
        }
        #endif
    }

    /// For a barcode that won't scan.
    private var enterBarcodeButton: some View {
        Button("Enter Barcode…", systemImage: "keyboard") { barcodeEntryShown = true }
            .accessibilityIdentifier("barcode-enter")
    }

    /// For a misread barcode, under its row.
    private var editBarcodeButton: some View {
        Button("Edit Barcode…", systemImage: "pencil") { barcodeEntryShown = true }
            .accessibilityIdentifier("barcode-edit")
    }

    #if os(macOS)
    /// Whole strings: Add Barcode has no No Barcode to mention.
    @ViewBuilder
    private var barcodeFooter: some View {
        if onBarcode != nil {
            Text(canTakePhoto
                ? "You can also drop or paste a photo here, or use File > Import from iPhone or iPad."
                : "You can also drop or paste a photo here, or use File > Import from iPhone or iPad. To scan with a camera, connect a camera or bring your iPhone close to this Mac, then open Add Barcode again.")
        } else {
            Text(canTakePhoto
                ? "You can also drop or paste a photo here, or use File > Import from iPhone or iPad. No barcode? Choose No Barcode to add photos of the label."
                : "You can also drop or paste a photo here, or use File > Import from iPhone or iPad. To scan with a camera, connect a camera or bring your iPhone close to this Mac, then open Scan Food again. No barcode? Choose No Barcode to add photos of the label.")
        }
    }
    #endif

    @ViewBuilder
    private func foundStep(_ product: BarcodeProduct) -> some View {
        Section {
            // Labelled like the Barcode and Source rows below them: an iOS
            // form otherwise shows a text field's label only while it's empty.
            LabeledContent("Name") {
                TextField("Name", text: $foundName)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("barcode-found-name")
            }
            LabeledContent("Brand") {
                TextField("Brand", text: $foundBrand)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("barcode-found-brand")
            }
            LabeledContent("Barcode") {
                Text(verbatim: product.gtin.displayCode).monospacedDigit()
            }
            .accessibilityIdentifier("barcode-found-code")
            editBarcodeButton
            if let foundSource {
                LabeledContent("Source") {
                    Text(verbatim: foundSource.name)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityIdentifier("barcode-found-source")
            }
        } header: {
            Text("Found")
        } footer: {
            Text("Save adds this food from a product database. Photos are optional. The front is kept with the food. The Nutrition Facts panel is read in the background to check the values, and anything that differs waits in To Review.")
        }
        // Below the fields that drive it: on the Mac a section that comes or
        // goes above a text field takes the keyboard focus from it.
        ProductMatchesSection(matches: foundMatches) { food in useExisting(food, for: product) }
        nutritionSection(product)
        // The check is always read in the background, whatever `reads` is.
        intelligenceNotice
        if LabelScanService.isStubbed {
            // UI tests can't use the camera on the Mac or the file panel.
            Section {
                Button("Use Sample Photos") {
                    photos.panel = LabelScanService.samplePhotos().panel
                }
                .accessibilityIdentifier("barcode-use-sample-photos")
            }
        }
        #if os(iOS)
        Section("Front") {
            photoRow(.front, retake: "Remove", identifier: "barcode")
        }
        Section("Nutrition Panel") {
            photoRow(.panel, retake: "Remove", identifier: "barcode")
        }
        #else
        slot(.front, title: "Front", identifier: "barcode-front")
        slot(.panel, title: "Nutrition Panel", identifier: "barcode-panel")
        #endif
    }

    /// Says up front when the label can't be read here, so the photos will
    /// wait in To Review.
    @ViewBuilder
    private var intelligenceNotice: some View {
        if let reason = LabelScanService.unavailableReason {
            Section {
                Label {
                    Text(reason.messageBeforeReading)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                }
                .accessibilityIdentifier("capture-intelligence-notice")
                #if os(iOS)
                if reason.canOpenSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open Settings", destination: url)
                }
                #endif
            }
        }
    }

    // MARK: Photo step

    @ViewBuilder
    private var photosStep: some View {
        if reads == .inBackground {
            intelligenceNotice
        }
        if case .photos(let gtin?) = step {
            Section {
                LabeledContent("Barcode") {
                    Text(verbatim: gtin.displayCode).monospacedDigit()
                }
                .accessibilityIdentifier("barcode-unknown-code")
                editBarcodeButton
            } footer: {
                Text("This barcode isn’t in your foods or the product data. Check it against the package, or add photos of the label to make a new food.")
            }
        } else if noBarcodeFound {
            Section {
                Label("No barcode was found in that photo.", systemImage: "barcode.viewfinder")
                    .accessibilityIdentifier("barcode-not-found")
                enterBarcodeButton
            }
        }
        if LabelScanService.isStubbed {
            // UI tests can't use the camera on the Mac or the file panel:
            // this reads the drawn samples.
            Section {
                Button("Use Sample Photos") {
                    photos = LabelScanService.samplePhotos()
                    readLabel()
                }
                .accessibilityIdentifier("capture-use-sample")
            }
        }
        photosContent
    }

    /// Reads the label: now, for review here, or in the background, where
    /// the scan waits in To Review with the scanned barcode, if any.
    /// Background reading skips the early work `preparedScan` does.
    private func readLabel() {
        switch reads {
        case .now:
            reviewing = true
        case .inBackground:
            let barcode = self.barcode
            let scan = modelContext.edit(undoManager: undoManager) {
                PendingScan.queue(
                    deviceID: ScanDevice.id,
                    barcode: barcode,
                    frontPhotoData: ScanPhotoData.jpeg(photos.front),
                    panelPhotoData: ScanPhotoData.jpeg(photos.panel),
                    in: modelContext
                )
            }
            PendingScanRunner.shared?.runWaitingScans()
            onQueue?(scan.persistentModelID)
            dismiss()
        }
    }

    // MARK: Actions

    /// Moves on to the front and panel photos. Reading now, the scan starts
    /// here, so the model is warm by Read Label. On iOS the camera opens for
    /// the front photo when it may (`opensCamera` false when photos were just
    /// added at the barcode step).
    private func showPhotos(barcode: GTIN?, opensCamera: Bool = true) {
        step = .photos(barcode)
        #if os(iOS)
        // The first shot straight away, unless the front is already here or
        // photos came from the barcode step.
        if opensCamera, photos.front == nil, Self.opensCameraByItself { cameraSlot = .front }
        #endif
        if reads == .now, preparedScan == nil {
            let scan = LabelScanService.prepareScan()
            LabelScanService.update(scan, with: photos)
            preparedScan = scan
        }
    }

    /// The product's energy, fat, carbohydrate and protein, read-only: the
    /// panel photo check is how a value gets corrected.
    private func nutritionSection(_ product: BarcodeProduct) -> some View {
        let preview = ProductNutritionPreview(product)
        return Section {
            nutritionRow("Energy", preview.energy.map { energyUnit.format(kilocalories: $0) }, identifier: "barcode-found-energy")
            nutritionRow("Fat", preview.fat.map { Nutrient.totalFat.format($0) }, identifier: "barcode-found-fat")
            nutritionRow(
                "Carbohydrate", preview.carbohydrate.map { Nutrient.totalCarbohydrate.format($0) },
                identifier: "barcode-found-carbohydrate")
            nutritionRow("Protein", preview.protein.map { Nutrient.protein.format($0) }, identifier: "barcode-found-protein")
            if let serving = product.serving {
                LabeledContent("Serving", value: serving.name)
                    .accessibilityIdentifier("barcode-found-serving")
            }
            if let package = product.package {
                LabeledContent("Package", value: package.name)
                    .accessibilityIdentifier("barcode-found-package")
            }
        } header: {
            Text(nutritionHeader(preview.basis))
        }
    }

    /// A missing value shows as a dash, never zero.
    private func nutritionRow(_ title: LocalizedStringKey, _ value: String?, identifier: String) -> some View {
        LabeledContent(title, value: value ?? "—")
            .accessibilityIdentifier(identifier)
    }

    private func nutritionHeader(_ basis: ProductNutritionPreview.Basis) -> String {
        switch basis {
        case .serving(let serving): String(localized: "Per \(serving.name)")
        case .per100Grams: String(localized: "Per 100 g")
        case .per100Milliliters: String(localized: "Per 100 ml")
        }
    }

    /// A barcode was read, typed or corrected: the user's own food, a
    /// bundled product, or a miss. Nothing is saved yet, and photos already
    /// in the slots stay there.
    private func found(_ gtin: GTIN) {
        barcodeReads += 1
        noBarcodeFound = false
        if let onBarcode {
            // Add Barcode: hand the code over. No lookup, and no photos kept.
            onBarcode(gtin)
            dismiss()
            return
        }
        if let food = BarcodeFoodStore.existingFood(for: gtin, in: modelContext) {
            if let onFindExisting { onFindExisting(food) } else { onChoose?(food) }
            dismiss()
        } else if let (product, source) = BarcodeFoodStore.bundledProduct(for: gtin, region: BarcodeRegion.current) {
            foundSource = source
            foundName = ProductNameCasing.display(product.name)
            foundBrand = product.brand.map(ProductNameCasing.display) ?? ""
            foundMatches = []
            searchedForMatches = false
            step = .found(product)
        } else {
            // A corrected barcode on the photo step stays there, with no
            // camera opening over it.
            let onPhotos = if case .photos = step { true } else { false }
            showPhotos(barcode: gtin, opensCamera: !onPhotos)
        }
    }

    /// The front photo as a food keeps it.
    private var frontThumbnail: Data? {
        photos.front.flatMap { LabelImage.thumbnailJPEG(from: $0) }
    }

    /// Saves the bundled product as a food, with the front photo if there is
    /// one, and queues the label check, in one undoable edit.
    private func save(_ product: BarcodeProduct, checking: Bool) {
        let thumbnail = frontThumbnail
        let food = modelContext.edit(undoManager: undoManager) { () -> Food? in
            guard let match = BarcodeFoodStore.food(
                for: product.gtin, region: BarcodeRegion.current, name: foundName, brand: foundBrand, thumbnailData: thumbnail,
                in: modelContext) else { return nil }
            let food: Food
            switch match {
            case .existing(let existing): food = existing
            case .created(let created, _, _): food = created
            }
            if checking { queueCheck(of: product, on: food) }
            return food
        }
        PendingScanRunner.shared?.runWaitingScans()
        if let food { onChoose?(food) }
        dismiss()
    }

    /// Queues the label check of a found product's food. Call it inside an
    /// edit.
    private func queueCheck(of product: BarcodeProduct, on food: Food) {
        PendingScan.queue(
            deviceID: ScanDevice.id,
            barcode: product.gtin,
            food: food,
            frontPhotoData: ScanPhotoData.jpeg(photos.front),
            panelPhotoData: ScanPhotoData.jpeg(photos.panel),
            in: modelContext
        )
    }

    /// What the found step searches the user's foods for: nil elsewhere.
    private struct FoundSearch: Hashable {
        var name: String
        var brand: String
    }

    private var foundSearch: FoundSearch? {
        guard case .found = step else { return nil }
        return FoundSearch(name: foundName, brand: foundBrand)
    }

    private func findMatches() async {
        guard case .found(let product) = step else { return }
        // Search straight away for the product's own name, then wait for
        // typing to pause. A newer name cancels this task.
        if searchedForMatches {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
        }
        searchedForMatches = true
        let name = foundName.trimmingCharacters(in: .whitespacesAndNewlines)
        let brand = foundBrand.trimmingCharacters(in: .whitespacesAndNewlines)
        // No barcode: the user's food with it was handled before this step,
        // and a barcode match would outrank the name and values.
        let description = FoodMatchDescription(
            name: name, brand: brand.isEmpty ? nil : brand,
            labelBasis: product.labelBasis, servingSizes: product.servingSizes, nutrients: product.nutrients)
        // Only foods that can take the barcode: one that has another
        // product's barcode keeps it (`BarcodeFoodStore.keep`), so Use
        // Existing couldn't do what it says.
        foundMatches = ((try? Food.duplicateCandidates(for: description, in: modelContext)) ?? [])
            .filter { $0.food.barcode == nil }
    }

    /// Use Existing: the food takes the barcode, and the panel photo's check
    /// (if any) is queued on it, in one undoable edit. The front photo goes
    /// on it when it has none. The food's name and values never change, and
    /// no food is created. A food that another device gave the barcode
    /// meanwhile keeps it: this one is used anyway.
    private func useExisting(_ food: Food, for product: BarcodeProduct) {
        let thumbnail = frontThumbnail
        modelContext.edit(undoManager: undoManager) {
            BarcodeFoodStore.useExisting(food, for: product.gtin, thumbnailData: thumbnail, in: modelContext)
            if photos.panel != nil { queueCheck(of: product, on: food) }
        }
        PendingScanRunner.shared?.runWaitingScans()
        onChoose?(food)
        dismiss()
    }

    /// A photo chosen at the barcode step for its barcode. Only the barcode
    /// is used, never the photo. With no barcode in it, Scan Food moves on
    /// to the photo step and says so, and Add Barcode stays and says so;
    /// both offer Enter Barcode…. Dropped if the sheet has moved on
    /// meanwhile.
    private func readBarcode(in image: CGImage) async {
        guard step == .barcode else { return }
        noBarcodeFound = false
        let gtin = await BarcodeReader.gtin(in: image)
        guard step == .barcode else { return }
        if let gtin {
            found(gtin)
        } else {
            noBarcodeFound = true
            if onBarcode == nil { showPhotos(barcode: nil, opensCamera: false) }
        }
    }

    /// Photos that come without a slot: a drop, a paste, an import or the
    /// presenter's. At the barcode step the first two are read for a
    /// barcode. The one showing it isn't kept, and the other goes in the
    /// slot it looks right for. With no barcode they fill the photo step's
    /// slots, as they do later.
    private func add(_ images: [CGImage]) async {
        guard !images.isEmpty else { return }
        guard step == .barcode else { return await addPhotos(images) }
        noBarcodeFound = false
        #if os(macOS)
        barcodeUnreadable = false
        #endif
        for image in images.prefix(2) {
            guard let gtin = await BarcodeReader.gtin(in: image) else { continue }
            found(gtin)
            // Nothing to add to when the barcode closed the sheet.
            if images.count > 1, step != .barcode {
                let assigned = await ImageImport.assign(Array(images.prefix(2)))
                photos.fill(from: assigned) { $0 === image }
            }
            return
        }
        noBarcodeFound = true
        // Add Barcode stays here and says so.
        if onBarcode == nil {
            showPhotos(barcode: nil, opensCamera: false)
            await addPhotos(images)
        }
    }

    #if os(iOS)
    // MARK: iOS photos

    /// Whether the camera may open without being asked: access already
    /// granted, a camera present, and not in UI tests, which tap Take Photo.
    private static var opensCameraByItself: Bool {
        AVCaptureDevice.authorizationStatus(for: .video) == .authorized
            && UIImagePickerController.isSourceTypeAvailable(.camera)
            && !LabelScanService.isStubbed
    }

    @ViewBuilder
    private var photosContent: some View {
        // Step 2 keeps the front photo in sight, with a way back to retake
        // it: above step 2's heading, as the step it came from.
        if photoStep == .panel, let front = photos.front {
            Section {
                frontRow(front)
            }
        }
        Section {
            Text(photoStep == .front
                ? "Take a photo of the product’s front, so the name and brand can be read. You can skip this."
                : "Now take a photo of the Nutrition Facts panel. Fill the frame with it and avoid glare.")
        } header: {
            Text(photoStep == .front ? "Step 1 of 2: Front" : "Step 2 of 2: Nutrition Panel")
        }
        Section {
            photoRow(photoStep == .front ? .front : .panel, retake: "Retake", identifier: nil)
        }
    }

    /// The front photo on step 2: a small thumbnail, its name and Retake,
    /// which clears it and goes back to step 1.
    private func frontRow(_ image: CGImage) -> some View {
        HStack {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            Text("Front")
            Spacer()
            Button("Retake") {
                photos.front = nil
                photoStep = .front
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("capture-front-retake")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("capture-front-row")
    }

    /// One slot's photo with a way to take it again, or its camera and
    /// Photos buttons. `identifier` nil gives the photo step's identifiers
    /// (`capture-camera`, `capture-library`, `capture-retake`), else
    /// `<identifier>-camera-<slot>` and so on.
    @ViewBuilder
    private func photoRow(_ slot: ScanSlot, retake: LocalizedStringKey, identifier: String?) -> some View {
        let id: (String) -> String = { action in
            identifier.map { "\($0)-\(action)-\(slot.rawValue)" } ?? "capture-\(action)"
        }
        if let image = photos[slot] {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: identifier == nil ? 320 : 200)
                .frame(maxWidth: .infinity)
            Button(retake, systemImage: "arrow.counterclockwise", role: .destructive) { photos[slot] = nil }
                .accessibilityIdentifier(identifier == nil ? "capture-retake" : id("remove"))
        } else {
            if UIImagePickerController.isSourceTypeAvailable(.camera) || LabelScanService.isStubbed {
                Button("Take Photo", systemImage: "camera") { cameraSlot = slot }
                    .accessibilityIdentifier(id("camera"))
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("Choose from Photos…", systemImage: "photo.on.rectangle")
            }
            .simultaneousGesture(TapGesture().onEnded { pickerSlot = slot })
            .accessibilityIdentifier(id("library"))
        }
    }

    @ViewBuilder
    private var readLabelButton: some View {
        switch photoStep {
        case .front:
            // With a front photo the sheet is already on the panel step.
            Button("Skip") { photoStep = .panel }
                .accessibilityIdentifier("capture-next")
        case .panel:
            Button(photos.panel == nil ? "Skip" : "Read Label") { readLabel() }
                .disabled(photos.isEmpty)
                .accessibilityIdentifier("capture-read")
        }
    }

    /// Photos that come without a slot: the first fills the current shot; a
    /// second, the panel. A front photo moves the sheet to the panel step.
    private func addPhotos(_ images: [CGImage]) async {
        guard let first = images.first else { return }
        photos[photoStep == .front ? .front : .panel] = first
        if photoStep == .front, images.count > 1 {
            photos.panel = images[1]
        }
    }

    private var cameraCoverShown: Binding<Bool> {
        Binding(get: { cameraSlot != nil }, set: { if !$0 { cameraSlot = nil } })
    }

    /// The system camera, or in stub mode (UI tests; the Simulator has no
    /// camera) a stand-in that returns a sample photo for the slot.
    @ViewBuilder
    private var camera: some View {
        if LabelScanService.isStubbed {
            let sample = LabelScanService.samplePhotos()
            StubCamera(photo: sample[cameraSlot ?? .front], onFinish: finishCapture)
        } else {
            CameraPicker(onFinish: finishCapture)
                .ignoresSafeArea()
        }
    }

    /// Closes the camera, keeping its photo for `addCapturedPhoto`.
    private func finishCapture(_ image: CGImage?) {
        capturedPhoto = image
        capturedSlot = cameraSlot
        cameraSlot = nil
    }

    /// Runs once the camera has finished closing.
    private func addCapturedPhoto() {
        guard let capturedPhoto, let slot = capturedSlot else { return }
        self.capturedPhoto = nil
        capturedSlot = nil
        photos[slot] = capturedPhoto
        // The panel next, once this camera has closed (not before: the form
        // must not change under a presentation, issue #56).
        // Only on the photo step: Product Found's photos are optional.
        if case .photos = step, slot == .front, photos.panel == nil, Self.opensCameraByItself { cameraSlot = .panel }
    }
    #else
    // MARK: Mac photos

    @ViewBuilder
    private var photosContent: some View {
        // One sentence on what to do; the other ways to add photos go in
        // the footer (issue #210, rule 7 in docs/ui-text.md).
        Section {
            Text("Add a photo of the product’s front and one of its Nutrition Facts panel.")
                .foregroundStyle(.secondary)
        } footer: {
            Text(canTakePhoto
                ? "You can also drop or paste photos here, or use File > Import from iPhone or iPad."
                : "You can also drop or paste photos here, or use File > Import from iPhone or iPad. To take photos, connect a camera or bring your iPhone close to this Mac, then open Scan Food again.")
        }
        slot(.front, title: "Front", identifier: "capture-front")
        slot(.panel, title: "Nutrition Panel", identifier: "capture-panel")
        Section {
            // A row of its own, so the label never truncates in the sheet.
            Button("Swap Front and Panel", systemImage: "arrow.up.arrow.down") {
                photos.swap()
                unreadable = []
                photosLoads = [:]
            }
            .disabled(photos.isEmpty)
            .accessibilityIdentifier("capture-swap")
        }
    }

    private func slot(_ slot: ScanSlot, title: LocalizedStringKey, identifier: String) -> some View {
        PhotoSlotSection(
            title: title,
            accessibilityName: slot == .front ? String(localized: "front photo") : String(localized: "nutrition panel photo"),
            identifier: identifier,
            image: photos[slot],
            message: unreadable.contains(slot) ? String(localized: "This file isn’t a photo HealthTracker can read.") : nil,
            canTakePhoto: canTakePhoto,
            choose: { source in choose(source, for: slot) },
            remove: {
                photos[slot] = nil
                unreadable.remove(slot)
                photosLoads[slot] = nil
            }
        )
    }

    private var readLabelButton: some View {
        Button("Read Label") { readLabel() }
            .disabled(photos.isEmpty)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("capture-read")
    }

    /// Dropped, pasted or imported photos, which come without a slot
    /// (`ScanSlots.placement(forAdding:)`).
    private func addPhotos(_ images: [CGImage]) async {
        switch photos.placement(forAdding: images.count) {
        case .slot(let slot):
            set(images[0], in: slot)
        case .guess:
            photos = await ImageImport.assign(Array(images.prefix(2)))
            unreadable = []
            photosLoads = [:]
        case nil:
            break
        }
    }

    /// The barcode step's sources, shown at their full width.
    @ViewBuilder
    private var barcodeSourceButtons: some View {
        Button("Choose File…") { choose(.file, for: nil) }
            .fixedSize()
            .accessibilityIdentifier("barcode-choose")
        Button("Choose from Photos…") { choose(.photos, for: nil) }
            .fixedSize()
            .accessibilityIdentifier("barcode-choose-photos")
        if canTakePhoto {
            Button("Scan with Camera…") { choose(.camera, for: nil) }
                .fixedSize()
                .accessibilityIdentifier("barcode-scan-camera")
        }
    }

    private func choose(_ source: PhotoSource, for slot: ScanSlot?) {
        target = slot
        switch source {
        case .file: fileImporterShown = true
        case .photos: photosPickerShown = true
        case .camera: cameraShown = true
        }
    }

    /// A photo from a slot's own button replaces that slot. `nil`, from a
    /// file or Photos item that couldn't be read, keeps the slot's photo and
    /// says why.
    private func set(_ image: CGImage?, in slot: ScanSlot) {
        if let image {
            photos[slot] = image
            unreadable.remove(slot)
            photosLoads[slot] = nil
        } else {
            unreadable.insert(slot)
        }
    }

    /// A file or Photos item chosen at the barcode step: read for a barcode.
    /// Dropped if the sheet has moved on meanwhile (a slow Photos load
    /// overtaken by the camera).
    private func addBarcodePhoto(_ image: CGImage?) {
        guard step == .barcode else { return }
        guard let image else {
            barcodeUnreadable = true
            return
        }
        barcodeUnreadable = false
        Task { await readBarcode(in: image) }
    }

    /// The camera for the barcode step (`target` is nil) or for a slot; in
    /// stub mode a stand-in that returns the sample photo.
    @ViewBuilder
    private var camera: some View {
        if let slot = target {
            if LabelScanService.isStubbed {
                StubCamera(photo: LabelScanService.samplePhotos()[slot], onFinish: finishCapture)
            } else {
                MacCamera(onFinish: finishCapture)
            }
        } else if LabelScanService.isStubbed {
            StubCamera(preview: LabelScanService.samplePhotos().front, onBarcode: finishBarcode)
        } else {
            MacCamera(onBarcode: finishBarcode)
        }
    }

    /// Closes the camera, keeping its photo for `useCameraResult`.
    private func finishCapture(_ image: CGImage?) {
        guard cameraShown else { return }
        capturedPhoto = image
        cameraShown = false
    }

    /// Closes the camera, keeping its barcode for `useCameraResult`. Only
    /// the first result counts, so a late one can't override Cancel.
    private func finishBarcode(_ gtin: GTIN?) {
        guard cameraShown else { return }
        scannedBarcode = gtin
        cameraShown = false
    }

    /// Runs once the camera has finished closing.
    private func useCameraResult() {
        if let gtin = scannedBarcode {
            scannedBarcode = nil
            found(gtin)
        } else if let photo = capturedPhoto, let slot = target {
            capturedPhoto = nil
            set(photo, in: slot)
        }
    }
    #endif
}

#if os(iOS)
/// The live barcode scanner, or why it can't run: camera access turned off
/// (with a way to Settings), or a device without the scanner.
private struct BarcodeScannerSection: View {
    let isPaused: Bool
    let onFound: (GTIN) -> Void

    @State private var access = CameraAccess.current
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            switch access {
            case .denied:
                ContentUnavailableView {
                    Label("Camera Access Is Off", systemImage: "camera.fill")
                        .accessibilityIdentifier("barcode-camera-denied")
                } description: {
                    Text("Turn on camera access for HealthTracker in Settings to scan barcodes. You can still choose a photo of the barcode.")
                } actions: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Button("Open Settings") { openURL(url) }
                            .accessibilityIdentifier("barcode-open-settings")
                    }
                }
            case .unavailable:
                Text("This device can’t scan barcodes with the camera. Choose a photo of the barcode instead.")
                    .foregroundStyle(.secondary)
            case .notDetermined, .available:
                LiveBarcodeScanner(isPaused: isPaused, onFound: onFound)
                    .frame(height: 280)
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel("Barcode scanner")
            }
        } footer: {
            if access == .available || access == .notDetermined {
                Text("Point the camera at the barcode.")
            }
        }
        .task {
            if access == .notDetermined {
                access = await AVCaptureDevice.requestAccess(for: .video) ? CameraAccess.current : .denied
            }
        }
    }
}

private enum CameraAccess: Equatable {
    case available
    case notDetermined
    case denied
    case unavailable

    /// UI tests pass this with the stub to see the denied state.
    static let stubDeniedArgument = "-stub-camera-denied"

    @MainActor
    static var current: CameraAccess {
        if ProcessInfo.processInfo.arguments.contains(stubDeniedArgument) { return .denied }
        if LabelScanService.isStubbed { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: return .denied
        case .notDetermined: return .notDetermined
        default: return DataScannerViewController.isSupported ? .available : .unavailable
        }
    }
}

/// VisionKit's live data scanner, through UIKit because SwiftUI has no
/// barcode scanner view. Reports the first valid retail barcode once.
private struct LiveBarcodeScanner: UIViewControllerRepresentable {
    let isPaused: Bool
    let onFound: (GTIN) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.isPaused = isPaused
        if isPaused {
            if scanner.isScanning { scanner.stopScanning() }
        } else if DataScannerViewController.isAvailable, !scanner.isScanning {
            try? scanner.startScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onFound: (GTIN) -> Void
        var isPaused = false
        private var reported = false

        init(onFound: @escaping (GTIN) -> Void) {
            self.onFound = onFound
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !reported, !isPaused else { return }
            for item in addedItems {
                guard case .barcode(let barcode) = item, let payload = barcode.payloadStringValue,
                      let gtin = GTIN(payload, symbology: BarcodeReader.symbology(barcode.observation.symbology))
                else { continue }
                reported = true
                dataScanner.stopScanning()
                onFound(gtin)
                return
            }
        }
    }
}
#endif

/// The user's foods that probably are the found product, above it, each
/// with Use Existing. Nothing changes unless the user picks one.
private struct ProductMatchesSection: View {
    let matches: [DuplicateFood]
    let use: (Food) -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    /// Every food in the store. Another window may merge or delete a match
    /// while the step is open: this query re-renders the section then, and
    /// `live` drops the match before its deleted model is read.
    @Query private var foods: [Food]

    private var live: [DuplicateFood] {
        let ids = Set(foods.map(\.persistentModelID))
        return matches.filter { !$0.food.isDeleted && ids.contains($0.food.persistentModelID) }
    }

    var body: some View {
        let live = live
        if !live.isEmpty {
            Section {
                ForEach(live, id: \.food.persistentModelID) { match in
                    DuplicateRow(duplicate: match, energyUnit: energyUnit, useIdentifier: "barcode-use-existing-\(match.food.name)") {
                        use(match.food)
                    }
                }
            } header: {
                Text("Already in Your Foods?")
                    .accessibilityIdentifier("barcode-matches-section")
            } footer: {
                Text("Use Existing adds this barcode to your food instead of making a new one.")
            }
        }
    }
}
