import Foundation
import UniformTypeIdentifiers

/// Finds the menu in what was pasted or dropped on the import sheet.
@MainActor
enum RestaurantImportSheetItems {
    static let types: [UTType] = [.pdf, .fileURL, .url, .plainText]

    /// The first PDF, else the first file, else the first web address or
    /// text. A file that isn't a PDF and text that isn't a link are returned
    /// too, so the sheet can say so.
    static func request(from providers: [NSItemProvider]) async -> RestaurantImportRequest? {
        for provider in providers {
            if let data = await data(from: provider, type: .pdf) {
                return .pdf(data, fileName: provider.suggestedName)
            }
        }
        var addresses: [URL] = []
        for provider in providers {
            if let url = await url(from: provider) { addresses.append(url) }
        }
        if let file = addresses.first(where: \.isFileURL) { return .file(file) }
        if let address = addresses.first { return .link(address.absoluteString) }
        for provider in providers {
            guard let data = await data(from: provider, type: .plainText) else { continue }
            let text = String(decoding: data, as: UTF8.self).trimmed
            if !text.isEmpty { return .link(text) }
        }
        return nil
    }

    /// The first PDF among files dropped on the Foods list, or `nil` when
    /// there's none, so the drop is taken as photos.
    static func pdfRequest(from providers: [NSItemProvider]) async -> RestaurantImportRequest? {
        for provider in providers {
            if let url = await url(from: provider), url.isFileURL {
                if case .nutritionPDF? = OpenedFile(url: url) { return .file(url) }
            } else if let data = await data(from: provider, type: .pdf) {
                return .pdf(data, fileName: provider.suggestedName)
            }
        }
        return nil
    }

    /// Loaded as an object, because a URL's data is encoded differently on iOS
    /// and the Mac.
    private static func url(from provider: NSItemProvider) async -> URL? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }

    private static func data(from provider: NSItemProvider, type: UTType) async -> Data? {
        guard provider.hasItemConformingToTypeIdentifier(type.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(for: type) { data, _ in continuation.resume(returning: data) }
        }
    }
}
