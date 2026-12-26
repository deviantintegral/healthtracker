import CoreGraphics
import Foundation
import LabelScanning
import QuickLook
import SwiftUI

/// One photo to show in Quick Look: its title (which becomes the file name Quick
/// Look displays) and where the pixels come from.
struct PreviewPhoto: Sendable {
    enum Source: Sendable {
        /// A stored JPEG, written as it is.
        case jpeg(Data)
        /// An in-memory image (a scan under review), encoded for the preview only.
        case image(CGImage)
    }

    var title: String
    var source: Source
}

/// What to preview. Build one with `.food` or `.scan`; each returns nil when
/// there is no photo, so a caller can hide its menu item.
struct PhotoPreviewRequest: Identifiable, Equatable {
    let id = UUID()
    var photos: [PreviewPhoto]
    /// The photo Quick Look shows first.
    var initialIndex = 0

    static func == (lhs: PhotoPreviewRequest, rhs: PhotoPreviewRequest) -> Bool {
        lhs.id == rhs.id
    }

    enum ScanPhoto: Sendable {
        case front, panel
    }

    /// A food's (or recipe's) stored photos, titled from its name: "Name" for one
    /// photo, "Name – Front" and "Name – Nutrition Panel" for two.
    static func food(name: String, front: Data?, panel: Data?) -> PhotoPreviewRequest? {
        let front = front.flatMap { $0.isEmpty ? nil : $0 }
        let panel = panel.flatMap { $0.isEmpty ? nil : $0 }
        let name = PhotoPreviewFiles.safeName(name)
        switch (front, panel) {
        case (nil, nil):
            return nil
        case let (photo?, nil), let (nil, photo?):
            return PhotoPreviewRequest(photos: [PreviewPhoto(title: name, source: .jpeg(photo))])
        case let (front?, panel?):
            return PhotoPreviewRequest(photos: [
                PreviewPhoto(title: String(localized: "\(name) – Front"), source: .jpeg(front)),
                PreviewPhoto(title: String(localized: "\(name) – Nutrition Panel"), source: .jpeg(panel)),
            ])
        }
    }

    /// A pending scan's stored photos, titled "Front" and "Nutrition Panel".
    static func scan(front: Data?, panel: Data?, initial: ScanPhoto = .front) -> PhotoPreviewRequest? {
        scanPhotos(
            front: front.flatMap { $0.isEmpty ? nil : PreviewPhoto.Source.jpeg($0) },
            panel: panel.flatMap { $0.isEmpty ? nil : PreviewPhoto.Source.jpeg($0) },
            initial: initial
        )
    }

    /// A scan under review, in memory. `initial` is the photo the user tapped.
    static func scan(front: CGImage?, panel: CGImage?, initial: ScanPhoto = .front) -> PhotoPreviewRequest? {
        scanPhotos(front: front.map { .image($0) }, panel: panel.map { .image($0) }, initial: initial)
    }

    private static func scanPhotos(
        front: PreviewPhoto.Source?, panel: PreviewPhoto.Source?, initial: ScanPhoto
    ) -> PhotoPreviewRequest? {
        var photos: [PreviewPhoto] = []
        var initialIndex = 0
        if let front {
            photos.append(PreviewPhoto(title: String(localized: "Front"), source: front))
        }
        if let panel {
            if initial == .panel { initialIndex = photos.count }
            photos.append(PreviewPhoto(title: String(localized: "Nutrition Panel"), source: panel))
        }
        return photos.isEmpty ? nil : PhotoPreviewRequest(photos: photos, initialIndex: initialIndex)
    }
}

/// The temporary files Quick Look opens. They live in one app-owned folder,
/// one subfolder per preview, so two windows' previews never delete each
/// other's files. A preview's subfolder is removed when it closes, and the
/// whole folder is emptied before the first preview after launch, so files
/// left by a quit never pile up.
enum PhotoPreviewFiles {
    struct Written: Sendable {
        var urls: [URL]
        var first: URL
    }

    struct WriteError: Error {}

    nonisolated static var folder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("PhotoPreview", isDirectory: true)
    }

    /// Empties `folder`, then writes each photo as `<safe title>.jpg`. Blocking:
    /// call it off the main actor. Throws if a photo can't be encoded or written.
    nonisolated static func write(
        _ photos: [PreviewPhoto], initialIndex: Int = 0, in folder: URL = PhotoPreviewFiles.folder
    ) throws -> Written {
        clear(folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var urls: [URL] = []
        for photo in photos {
            let data: Data
            switch photo.source {
            case .jpeg(let jpeg):
                data = jpeg
            case .image(let image):
                guard let encoded = LabelImage.thumbnailJPEG(
                    from: image, longestSide: max(image.width, image.height), quality: 0.9
                ) else { throw WriteError() }
                data = encoded
            }
            let base = safeName(photo.title)
            var url = folder.appendingPathComponent(base + ".jpg")
            // Two photos with the same title would overwrite each other.
            var suffix = 2
            while urls.contains(url) {
                url = folder.appendingPathComponent("\(base) \(suffix).jpg")
                suffix += 1
            }
            try data.write(to: url)
            urls.append(url)
        }
        guard let first = urls.indices.contains(initialIndex) ? urls[initialIndex] : urls.first else {
            throw WriteError()
        }
        return Written(urls: urls, first: first)
    }

    /// Empties the folder.
    nonisolated static func clear(_ folder: URL = PhotoPreviewFiles.folder) {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The subfolder for one preview.
    nonisolated static func folder(for id: UUID) -> URL {
        folder.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    /// Empties the whole folder the first time it's called after launch,
    /// removing files a previous run left while a preview was open.
    nonisolated static func clearOnce() {
        _ = clearedAtLaunch
    }

    private nonisolated static let clearedAtLaunch: Bool = {
        clear()
        return true
    }()

    /// A name made safe as a file name: no `/` or `:`, trimmed, "Photo" if empty.
    nonisolated static func safeName(_ name: String) -> String {
        let spaced = String(name.map { $0 == "/" || $0 == ":" || $0.isNewline ? " " : $0 })
        let cleaned = spaced
            .split(separator: " ", omittingEmptySubsequences: true)
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ".").union(.whitespacesAndNewlines))
        return cleaned.isEmpty ? String(localized: "Photo") : cleaned
    }
}

extension View {
    /// Shows `request`'s photos in Quick Look (a full-screen preview on iOS, the
    /// Quick Look panel on macOS) and sets it back to nil. Empties the temporary
    /// files when the preview closes. Attach it to a sheet's root view when used
    /// inside a sheet.
    func photoPreview(_ request: Binding<PhotoPreviewRequest?>) -> some View {
        modifier(PhotoPreviewModifier(request: request))
    }
}

private struct PhotoPreviewModifier: ViewModifier {
    @Binding var request: PhotoPreviewRequest?
    @State private var selection: URL?
    @State private var urls: [URL] = []
    @State private var failed = false
    /// This preview's own subfolder, while it has files.
    @State private var folder: URL?

    func body(content: Content) -> some View {
        content
            .quickLookPreview($selection, in: urls)
            .onChange(of: request) { _, new in
                guard let new else { return }
                request = nil
                Task { await open(new) }
            }
            .onChange(of: selection) { _, new in
                if new == nil {
                    urls = []
                    if let folder { PhotoPreviewFiles.clear(folder) }
                    folder = nil
                }
            }
            .alert("The photo couldn’t be opened.", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            }
            // Nothing else can present over either. The Mac's Quick Look is a
            // panel beside the window, so it holds nothing up.
            #if os(iOS)
            .countsAsOpenForm(while: selection != nil || failed)
            #else
            .countsAsOpenForm(while: failed)
            #endif
    }

    private func open(_ request: PhotoPreviewRequest) async {
        let photos = request.photos
        let index = request.initialIndex
        let previous = folder
        let subfolder = PhotoPreviewFiles.folder(for: request.id)
        folder = subfolder
        let written = await Task.detached {
            PhotoPreviewFiles.clearOnce()
            if let previous { PhotoPreviewFiles.clear(previous) }
            return try? PhotoPreviewFiles.write(photos, initialIndex: index, in: subfolder)
        }.value
        guard let written else {
            PhotoPreviewFiles.clear(subfolder)
            failed = true
            return
        }
        urls = written.urls
        selection = written.first
    }
}
