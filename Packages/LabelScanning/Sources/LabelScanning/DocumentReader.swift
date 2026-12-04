import CoreGraphics
import Foundation
import Vision

/// The text Vision found in one photo.
public struct RecognizedPage: Equatable, Sendable {
    /// All recognised text in reading order.
    public var transcript: String
    /// Text lines, largest type first: on a product front, the name and
    /// brand usually come first.
    public var prominentLines: [String]
    /// Table rows as cell text, for example ["Fat / Lipides 8 g", "10 %"].
    public var tableRows: [[String]]

    public init(transcript: String = "", prominentLines: [String] = [], tableRows: [[String]] = []) {
        self.transcript = transcript
        self.prominentLines = prominentLines
        self.tableRows = tableRows
    }

    public var isEmpty: Bool { transcript.isEmpty && tableRows.isEmpty }
}

/// Reads text and tables from a photo on-device with Vision's document
/// recognition.
public struct DocumentReader: Sendable {
    public init() {}

    public func read(_ image: CGImage) async throws -> RecognizedPage {
        var request = RecognizeDocumentsRequest()
        // Canadian labels are bilingual English and French.
        request.textRecognitionOptions.automaticallyDetectLanguage = true
        request.textRecognitionOptions.recognitionLanguages = [Locale.Language(identifier: "en"), Locale.Language(identifier: "fr")]
        let observations = try await request.perform(on: image, orientation: nil)
        guard let document = observations.first?.document else { return RecognizedPage() }

        let lines = document.text.lines
            .sorted { $0.boundingBox.height > $1.boundingBox.height }
            .map(\.transcript)
        let rows = document.tables.flatMap { table in
            table.rows.map { row in row.map(\.content.text.transcript) }
        }
        return RecognizedPage(transcript: document.text.transcript, prominentLines: lines, tableRows: rows)
    }
}
