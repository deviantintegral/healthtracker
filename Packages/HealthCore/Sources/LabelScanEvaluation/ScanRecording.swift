import Foundation
import HealthCore

/// One fixture's evaluation runs (`recording.json`): what OCR read and what
/// the model answered, so HealthCore's rules can be replayed without Apple
/// Intelligence. The evaluation writes it; never edit it by hand.
public struct ScanRecording: Codable, Equatable, Sendable {
    public struct Run: Codable, Equatable, Sendable {
        public var front: RecognizedPage
        public var panel: RecognizedPage
        /// The model's raw reading. Nil when the scan gave no draft.
        public var reading: ScannedLabel?
        /// The `ReadingStrategy` raw value. Nil when the scan gave no draft.
        public var strategy: String?
        /// Why there's no draft. Nil when there is one.
        public var failure: String?

        public init(
            front: RecognizedPage, panel: RecognizedPage,
            reading: ScannedLabel?, strategy: String?, failure: String? = nil
        ) {
            self.front = front
            self.panel = panel
            self.reading = reading
            self.strategy = strategy
            self.failure = failure
        }
    }

    /// The macOS version the runs were made on.
    public var macOS: String
    /// The scan language's identifier, such as "en".
    public var language: String
    public var runs: [Run]

    public init(macOS: String, language: String, runs: [Run]) {
        self.macOS = macOS
        self.language = language
        self.runs = runs
    }

    private static let fileName = "recording.json"

    /// Reads the recording in a product's fixture folder.
    public static func load(_ product: URL) throws -> ScanRecording {
        try JSONDecoder().decode(ScanRecording.self, from: Data(contentsOf: product.appending(path: fileName)))
    }

    /// Writes the recording into a product's fixture folder, with sorted keys
    /// and one value per line, so diffs read well.
    public func save(to product: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(self)
        data.append(UInt8(ascii: "\n"))
        try data.write(to: product.appending(path: Self.fileName), options: .atomic)
    }
}
