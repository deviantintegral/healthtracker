import CoreGraphics
import Foundation
import HealthCore
import LabelScanning
import SwiftUI
import UniformTypeIdentifiers

/// Turns dropped, pasted, picked and imported images into photos for a scan.
@MainActor
enum ImageImport {
    /// Photos are decoded at most this large; OCR and the model gain
    /// nothing from more.
    static let maxPixelSize = 4096

    static let contentTypes: [UTType] = [.image, .fileURL]

    static func image(from data: Data) -> CGImage? {
        LabelImage.load(data: data, maxPixelSize: maxPixelSize)
    }

    /// A user-selected file, read inside its security scope.
    static func image(contentsOf url: URL) -> CGImage? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return LabelImage.load(contentsOf: url, maxPixelSize: maxPixelSize)
    }

    static func images(from providers: [NSItemProvider]) async -> [CGImage] {
        var images: [CGImage] = []
        await stubDelay()
        for provider in providers {
            if let image = await image(from: provider) { images.append(image) }
        }
        return images
    }

    /// In stub mode, waits for `-stub-image-import-delay <seconds>` (none by
    /// default), so a UI test can open a form before the images arrive.
    private static func stubDelay() async {
        let delay = UserDefaults.standard.double(forKey: "stub-image-import-delay")
        guard LabelScanService.isStubbed, delay > 0 else { return }
        try? await Task.sleep(for: .seconds(delay))
    }

    private static func image(from provider: NSItemProvider) async -> CGImage? {
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
           let data = await data(from: provider, type: .image) {
            return image(from: data)
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier),
           let data = await data(from: provider, type: .fileURL),
           let url = URL(dataRepresentation: data, relativeTo: nil) {
            return image(contentsOf: url)
        }
        return nil
    }

    private static func data(from provider: NSItemProvider, type: UTType) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(for: type) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }

    /// Assigns images to front and panel. The image whose text looks like a
    /// nutrition panel is the panel; otherwise the order is kept. The user
    /// can swap them.
    static func assign(_ images: [CGImage]) async -> ScanPhotos {
        guard let first = images.first else { return ScanPhotos() }
        let second = images.dropFirst().first
        let firstIsPanel = await looksLikePanel(first)
        guard let second else {
            return firstIsPanel ? ScanPhotos(front: nil, panel: first) : ScanPhotos(front: first, panel: nil)
        }
        if firstIsPanel, !(await looksLikePanel(second)) {
            return ScanPhotos(front: second, panel: first)
        }
        return ScanPhotos(front: first, panel: second)
    }

    private static func looksLikePanel(_ image: CGImage) async -> Bool {
        guard !LabelScanService.isStubbed else { return false }
        let page = (try? await DocumentReader().read(LabelPhoto(image))) ?? RecognizedPage()
        return NutritionPanelDetector.isLikelyPanel(text: page.transcript)
    }
}

#if os(macOS)
extension View {
    /// Accepts images by drag and drop, paste (⌘V) and Continuity Camera
    /// (File > Import from iPhone or iPad). With `onDroppedPDFs`, dropped PDFs
    /// go there instead: restaurants' menus, not photos. Photos dropped with
    /// them still go to `add`.
    func importsImages(
        onDroppedPDFs: (@MainActor ([RestaurantImportRequest]) -> Void)? = nil,
        _ add: @escaping @MainActor ([CGImage]) -> Void
    ) -> some View {
        let types = ImageImport.contentTypes + (onDroppedPDFs == nil ? [] : [.pdf])
        return onDrop(of: types, isTargeted: nil) { providers in
            Task {
                var photos = providers
                if let onDroppedPDFs {
                    let sorted = await RestaurantImportSheetItems.sorted(providers)
                    if !sorted.menus.isEmpty { onDroppedPDFs(sorted.menus) }
                    photos = sorted.photos
                }
                if !photos.isEmpty { add(await ImageImport.images(from: photos)) }
            }
            return true
        }
        .onPasteCommand(of: ImageImport.contentTypes) { providers in
            Task { add(await ImageImport.images(from: providers)) }
        }
        .importsItemProviders([.image]) { providers in
            Task { add(await ImageImport.images(from: providers)) }
            return true
        }
    }
}
#endif
