import Foundation

/// Why a file couldn't be read as a backup.
public enum HealthBackupError: Error, Equatable, Sendable {
    /// The file isn't JSON at all.
    case notJSON
    /// The file is JSON, but not a HealthTracker backup (no format marker).
    case notABackup
    /// The file is a HealthTracker backup, but its required parts are
    /// missing or damaged.
    case damaged
}

/// A decoded backup and what the restore confirmation needs to know about
/// its version.
public struct DecodedHealthBackup: Equatable, Sendable {
    public var backup: HealthBackup
    /// The format version the file declares.
    public var formatVersion: Int

    /// Whether a newer app wrote the file. It still restores, but fields this
    /// version doesn't know are left out, so the UI warns first.
    public var isNewerThanApp: Bool { formatVersion > HealthBackup.currentFormatVersion }
}

/// Reads and writes `HealthBackup` as JSON.
public enum HealthBackupCodec {
    /// Pretty-printed JSON with sorted keys, so files diff well and people
    /// can read them. Dates are ISO 8601 in UTC with milliseconds.
    public static func encode(_ backup: HealthBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(fractionalISO8601))
        }
        return try encoder.encode(backup)
    }

    /// Decodes any version of the format. Throws `HealthBackupError`.
    public static func decode(_ data: Data) throws(HealthBackupError) -> DecodedHealthBackup {
        guard (try? JSONSerialization.jsonObject(with: data)) != nil else { throw .notJSON }
        guard let header = try? JSONDecoder().decode(Header.self, from: data),
              header.format == HealthBackup.formatMarker
        else { throw .notABackup }
        guard let version = header.formatVersion else { throw .damaged }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = parseDate(text) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not an ISO 8601 date: \(text)")
        }
        do {
            var backup = try decoder.decode(HealthBackup.self, from: data)
            // Re-saving a newer file writes this app's version.
            backup.formatVersion = HealthBackup.currentFormatVersion
            return DecodedHealthBackup(backup: backup, formatVersion: version)
        } catch {
            throw .damaged
        }
    }

    private struct Header: Decodable {
        var format: String?
        var formatVersion: Int?
    }

    private static let fractionalISO8601 = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// Accepts ISO 8601 with or without fractional seconds, so a hand-edited
    /// file still reads.
    private static func parseDate(_ text: String) -> Date? {
        if let date = try? Date(text, strategy: fractionalISO8601) { return date }
        return try? Date(text, strategy: .iso8601)
    }
}
