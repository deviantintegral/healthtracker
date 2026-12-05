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
    /// A newer app wrote the file in a format version this app can't read.
    /// The version only goes up when existing data must be read differently,
    /// so reading it as an older version could restore wrong values.
    case newerVersion(Int)
}

/// A decoded backup and the format version its file declared.
public struct DecodedHealthBackup: Equatable, Sendable {
    public var backup: HealthBackup
    /// The format version the file declares, never above
    /// `HealthBackup.currentFormatVersion`.
    public var formatVersion: Int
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
            try container.encode(millisecondString(date))
        }
        return try encoder.encode(backup)
    }

    /// Decodes any version of the format up to this app's. Throws
    /// `HealthBackupError`.
    public static func decode(_ data: Data) throws(HealthBackupError) -> DecodedHealthBackup {
        guard (try? JSONSerialization.jsonObject(with: data)) != nil else { throw .notJSON }
        guard let header = try? JSONDecoder().decode(Header.self, from: data),
              header.format == HealthBackup.formatMarker
        else { throw .notABackup }
        guard let version = header.formatVersion, version >= 1 else { throw .damaged }
        guard version <= HealthBackup.currentFormatVersion else { throw .newerVersion(version) }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = parseDate(text) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not an ISO 8601 date: \(text)")
        }
        do {
            var backup = try decoder.decode(HealthBackup.self, from: data)
            // Re-saving an older file writes this app's version.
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

    /// `date` as a file keeps it: whole milliseconds since 1970, rounded.
    /// Two dates within the same millisecond are equal once written, so
    /// anything that orders records for a file (`BackupExporter`) compares
    /// these rather than the dates: a restore would otherwise turn their
    /// order into a tie and export them in a different order.
    public static func milliseconds(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }

    /// ISO 8601 in UTC, rounded to the millisecond. The fraction is written
    /// from whole milliseconds rather than by the formatter, which truncates
    /// the binary value: a date read back from a file could otherwise be
    /// written 1 ms earlier, drifting on every export and restore.
    static func millisecondString(_ date: Date) -> String {
        let milliseconds = Double(self.milliseconds(date))
        let seconds = (milliseconds / 1000).rounded(.down)
        let fraction = Int(milliseconds - seconds * 1000)
        let whole = Date(timeIntervalSince1970: seconds).formatted(.iso8601)
        return String(whole.dropLast()) + String(format: ".%03dZ", fraction)
    }

    /// Accepts ISO 8601 with or without fractional seconds, so a hand-edited
    /// file still reads.
    private static func parseDate(_ text: String) -> Date? {
        if let date = try? Date(text, strategy: fractionalISO8601) { return date }
        return try? Date(text, strategy: .iso8601)
    }
}
