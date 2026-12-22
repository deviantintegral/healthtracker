/// The text OCR found in one photo (LabelScanning's `DocumentReader`).
public struct RecognizedPage: Equatable, Codable, Sendable {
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
