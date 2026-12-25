import CoreGraphics
import Foundation
import HealthCore
import Vision

/// Reads text and tables from a photo on-device with Vision's document
/// recognition.
public struct DocumentReader: Sendable {
    private let languages: [Locale.Language]

    /// - Parameter language: tried first; English and French always follow,
    ///   because Canadian labels are bilingual.
    public init(language: ScanLanguage = .english) {
        languages = language.recognitionLanguages.map { Locale.Language(identifier: $0) }
    }

    public func read(_ photo: LabelPhoto) async throws -> RecognizedPage {
        try await read(photo.image)
    }

    /// Uses document recognition (text plus table structure) and falls back
    /// to plain text recognition when that fails. Document recognition
    /// throws on some machines, such as CI's virtual Macs.
    public func read(_ image: CGImage) async throws -> RecognizedPage {
        do {
            return try await readDocument(image)
        } catch {
            return try await readText(image)
        }
    }

    private func readText(_ image: CGImage) async throws -> RecognizedPage {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.automaticallyDetectsLanguage = true
        request.recognitionLanguages = languages
        let observations = try await request.perform(on: image, orientation: nil)
        let lines = observations.sorted { $0.boundingBox.height > $1.boundingBox.height }.map(\.transcript)
        return RecognizedPage(transcript: observations.map(\.transcript).joined(separator: "\n"), prominentLines: lines)
    }

    private func readDocument(_ image: CGImage) async throws -> RecognizedPage {
        var request = RecognizeDocumentsRequest()
        request.textRecognitionOptions.automaticallyDetectLanguage = true
        request.textRecognitionOptions.recognitionLanguages = languages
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
