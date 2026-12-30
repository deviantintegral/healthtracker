import Foundation

/// The outcome of a label scan run in the background, as stored on a pending
/// scan until the user reviews it. It is AI output: the app only ever shows
/// it for review, never saves it on its own.
public enum PendingScanResult: Codable, Equatable, Sendable {
    /// The label was read.
    case draft(LabelDraft)
    /// No model could run, such as with Apple Intelligence turned off. The
    /// user can still fill in the form from the photos.
    case unavailable(message: String, canOpenSettings: Bool)
    /// The models failed.
    case failed(message: String)

    /// Encoded as stored in the database.
    public func encoded() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(self)
    }

    public static func decode(_ data: Data?) -> PendingScanResult? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(PendingScanResult.self, from: data)
    }
}

extension LabelFlag: Codable {
    private enum CodingKeys: String, CodingKey {
        case field, reason, stated, computed, parent, row, read, words, spaced, phrase
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let key = try container.decode(String.self, forKey: .field)
        guard let field = LabelField(key: key) else {
            throw DecodingError.dataCorruptedError(forKey: .field, in: container, debugDescription: "Unknown field \(key)")
        }
        let reason: Reason
        switch try container.decode(String.self, forKey: .reason) {
        case "energyMismatch":
            reason = .energyMismatch(
                stated: try container.decode(Double.self, forKey: .stated),
                computed: try container.decode(Double.self, forKey: .computed)
            )
        case "exceedsParent":
            let raw = try container.decode(String.self, forKey: .parent)
            guard let parent = Nutrient(rawValue: raw) else {
                throw DecodingError.dataCorruptedError(forKey: .parent, in: container, debugDescription: "Unknown nutrient \(raw)")
            }
            reason = .exceedsParent(parent)
        case "implausible": reason = .implausible
        case "missingServingWeight": reason = .missingServingWeight
        case "missing": reason = .missing
        case "unmappedRow": reason = .unmappedRow(try container.decode(String.self, forKey: .row))
        case "replacedFromText":
            reason = .replacedFromText(
                read: try container.decode(Double.self, forKey: .read),
                stated: try container.decode(Double.self, forKey: .stated)
            )
        case "filledFromText": reason = .filledFromText
        case "unconfirmed": reason = .unconfirmed
        case "notOnPackage": reason = .notOnPackage(try container.decode([String].self, forKey: .words))
        case "joinedBrand": reason = .joinedBrand(try container.decode(String.self, forKey: .spaced))
        case "claim": reason = .claim(try container.decode(String.self, forKey: .phrase))
        default: reason = .modelUncertain
        }
        self.init(field: field, reason: reason)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(field.key, forKey: .field)
        switch reason {
        case .energyMismatch(let stated, let computed):
            try container.encode("energyMismatch", forKey: .reason)
            try container.encode(stated, forKey: .stated)
            try container.encode(computed, forKey: .computed)
        case .exceedsParent(let parent):
            try container.encode("exceedsParent", forKey: .reason)
            try container.encode(parent.rawValue, forKey: .parent)
        case .implausible: try container.encode("implausible", forKey: .reason)
        case .missingServingWeight: try container.encode("missingServingWeight", forKey: .reason)
        case .missing: try container.encode("missing", forKey: .reason)
        case .unmappedRow(let row):
            try container.encode("unmappedRow", forKey: .reason)
            try container.encode(row, forKey: .row)
        case .modelUncertain: try container.encode("modelUncertain", forKey: .reason)
        case .replacedFromText(let read, let stated):
            try container.encode("replacedFromText", forKey: .reason)
            try container.encode(read, forKey: .read)
            try container.encode(stated, forKey: .stated)
        case .filledFromText: try container.encode("filledFromText", forKey: .reason)
        case .unconfirmed: try container.encode("unconfirmed", forKey: .reason)
        case .notOnPackage(let words):
            try container.encode("notOnPackage", forKey: .reason)
            try container.encode(words, forKey: .words)
        case .joinedBrand(let spaced):
            try container.encode("joinedBrand", forKey: .reason)
            try container.encode(spaced, forKey: .spaced)
        case .claim(let phrase):
            try container.encode("claim", forKey: .reason)
            try container.encode(phrase, forKey: .phrase)
        }
    }
}
