import Foundation

/// The committed label photos in `LabelScanningEvaluation/Fixtures`.
enum Fixtures {
    static let directory = URL(filePath: #filePath)
        .deletingLastPathComponent() // LabelScanningTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // LabelScanning
        .deletingLastPathComponent() // Packages
        .deletingLastPathComponent() // repository root
        .appending(path: "LabelScanningEvaluation/Fixtures")

    static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff"]

    /// Every image file under the fixtures folder.
    static func images() -> [URL] {
        guard let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil) else { return [] }
        return enumerator
            .compactMap { $0 as? URL }
            .filter { imageExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.path < $1.path }
    }

    /// Product folders: each holds `front.jpg`, `panel.jpg` and `expected.json`.
    static func products() -> [URL] {
        let contents = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        return contents
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
