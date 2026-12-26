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

    /// Sorts what was dropped on the Foods list: a menu to import for every
    /// PDF, and the rest, to take as photos.
    static func sorted(
        _ providers: [NSItemProvider]
    ) async -> (menus: [RestaurantImportRequest], photos: [NSItemProvider]) {
        var menus: [RestaurantImportRequest] = []
        var photos: [NSItemProvider] = []
        for provider in providers {
            if let url = await url(from: provider), url.isFileURL {
                if isPDF(url) { menus.append(.file(url)) } else { photos.append(provider) }
            } else if let data = await data(from: provider, type: .pdf) {
                menus.append(.pdf(data, fileName: provider.suggestedName))
            } else {
                photos.append(provider)
            }
        }
        return (menus, photos)
    }

    /// Whether a dropped file is named as a PDF and starts as one. A file
    /// that can't be read goes by its name, so the import can say why. Only
    /// the first bytes are read: the file may be large.
    private static func isPDF(_ url: URL) -> Bool {
        guard UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true else { return false }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let handle = try? FileHandle(forReadingFrom: url) else { return true }
        defer { try? handle.close() }
        do {
            return try handle.read(upToCount: 5) == Data("%PDF-".utf8)
        } catch {
            return true
        }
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
