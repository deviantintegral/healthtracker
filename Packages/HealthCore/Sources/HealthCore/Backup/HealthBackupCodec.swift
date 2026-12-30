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
    /// The version goes up when existing data must be read differently or
    /// when a whole kind of record would be lost, so reading it as an older
    /// version could restore wrong values or silently drop data.
    case newerVersion(Int)
    /// The file is a shared recipe (`SharedRecipeCodec`), not a backup.
    case isSharedRecipe
}

/// A decoded backup and the format version its file declared.
public struct DecodedHealthBackup: Equatable, Sendable {
    public var backup: HealthBackup
    /// The format version the file declares, never above
    /// `HealthBackup.currentFormatVersion`.
    public var formatVersion: Int
}

/// Reads and writes `HealthBackup` files.
///
/// Version 4 (what `encode` writes, saved as `.htbackup`) is version 3 with
/// nutrient goals, and version 3 is version 2 with restaurant menus. All
/// three are a zip archive: `backup.json` first, deflated, then each photo
/// as a JPEG file under `photos/`, stored (JPEGs don't compress further).
/// `backup.json` has the same keys and conventions as version 1, except that
/// `thumbnail`, `frontPhoto` and `panelPhoto` hold the photo's path in the
/// archive.
/// Version 1 is that JSON on its own with base64 photos; it still decodes.
///
/// `ZipArchive` only knows the zip format; every backup-specific rule
/// (entry names, where `backup.json` may sit) is here.
public enum HealthBackupCodec {
    /// The JSON document's name in the archive.
    static let documentName = "backup.json"

    /// Writes a version-4 archive. Its JSON is pretty-printed with sorted
    /// keys, so files diff well and people can read them, and dates are
    /// ISO 8601 in UTC with milliseconds. Every entry is dated `exportedAt`,
    /// so the same backup always gives the same bytes.
    public static func encode(_ backup: HealthBackup) throws -> Data {
        let photos = PhotoFiles(foods: backup.foods, pendingScans: backup.pendingScans)
        return try archive(backup, named: documentName, photos: photos, modified: backup.exportedAt)
    }

    /// An archive of `document` as JSON named `name`, deflated, followed by
    /// its photos, stored, every entry dated `modified`. Shared with
    /// `SharedRecipeCodec`.
    static func archive(_ document: some Encodable, named name: String, photos: PhotoFiles, modified: Date?) throws -> Data {
        let json = try encoder(photos: photos).encode(document)
        let entries = [ZipArchive.Entry(name: name, data: json, compressed: true)]
            + photos.files.map { ZipArchive.Entry(name: $0.path, data: $0.data, compressed: false) }
        return try ZipArchive.write(entries, modified: modified)
    }

    /// The JSON conventions of every HealthTracker file: pretty-printed,
    /// sorted keys, millisecond UTC dates, and each photo written as its
    /// path in the archive.
    static func encoder(photos: PhotoFiles) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(millisecondString(date))
        }
        // Photos are the files' only Data fields: each is written as its
        // path. A Data field without a path is a programming error (a new
        // photo field `PhotoFiles` doesn't know), so it fails loudly rather
        // than writing a path with no file behind it.
        encoder.dataEncodingStrategy = .custom { _, encoder in
            guard let path = photos.path(at: encoder.codingPath) else {
                throw EncodingError.invalidValue(Data(), EncodingError.Context(
                    codingPath: encoder.codingPath, debugDescription: "No archive path for this Data field."
                ))
            }
            var container = encoder.singleValueContainer()
            try container.encode(path)
        }
        return encoder
    }

    /// The decoder for `encoder(photos:)`'s output; dates may also lack
    /// fractional seconds. With `photos`, each photo is a path looked up
    /// there (a missing one fails the field, which the records' lenient
    /// decoding reads as nil); without, photos are base64 (version 1).
    static func decoder(photos: [String: Data]?) -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = parseDate(text) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not an ISO 8601 date: \(text)")
        }
        if let photos {
            decoder.dataDecodingStrategy = .custom { decoder in
                let container = try decoder.singleValueContainer()
                let path = try container.decode(String.self)
                if let photo = photos[path] { return photo }
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "No archive entry \(path)")
            }
        }
        return decoder
    }

    /// Decodes any version of the format up to this app's: an archive
    /// (version 2 or later), or JSON on its own (version 1, or a `backup.json`
    /// taken out of an archive, whose photos then read as nil). Throws
    /// `HealthBackupError`.
    public static func decode(_ data: Data) throws(HealthBackupError) -> DecodedHealthBackup {
        guard ZipArchive.isZip(data) else { return try decodeDocument(data, photos: [:]) }

        let entries: [String: Data]
        do {
            entries = try ZipArchive.read(data)
        } catch {
            throw .damaged
        }
        guard let folder = documentFolder(named: documentName, in: entries.keys), let document = entries[folder + documentName] else {
            if documentFolder(named: SharedRecipeCodec.documentName, in: entries.keys) != nil { throw .isSharedRecipe }
            throw .notABackup
        }
        let photos = files(in: entries, under: folder)
        do {
            return try decodeDocument(document, photos: photos)
        } catch .notJSON {
            throw .notABackup
        } catch {
            throw error
        }
    }

    /// The folder ("" or "Name/") holding the JSON document `document`:
    /// the archive's root, or else its one top-level folder. Entries in
    /// `__MACOSX/` (Finder's metadata) and any others are ignored.
    static func documentFolder(named document: String, in names: some Sequence<String>) -> String? {
        var folders: [String] = []
        for name in names {
            if name == document { return "" }
            let parts = name.split(separator: "/", omittingEmptySubsequences: false)
            if parts.count == 2, parts[1] == document, !parts[0].isEmpty, parts[0] != "__MACOSX" {
                folders.append(parts[0] + "/")
            }
        }
        return folders.count == 1 ? folders[0] : nil
    }

    /// The entries in `folder`, by their path relative to it. Photo paths
    /// are relative to the JSON document, which a zip tool may have put in
    /// a folder.
    static func files(in entries: [String: Data], under folder: String) -> [String: Data] {
        var files: [String: Data] = [:]
        for (name, value) in entries where name.hasPrefix(folder) {
            files[String(name.dropFirst(folder.count))] = value
        }
        return files
    }

    /// Decodes the JSON document. From version 2 a photo is a path looked up
    /// in `photos`; one that isn't there reads as nil, through the records'
    /// lenient decoding.
    private static func decodeDocument(_ data: Data, photos: [String: Data]) throws(HealthBackupError) -> DecodedHealthBackup {
        guard (try? JSONSerialization.jsonObject(with: data)) != nil else { throw .notJSON }
        guard let header = try? JSONDecoder().decode(Header.self, from: data),
              header.format == HealthBackup.formatMarker
        else { throw .notABackup }
        guard let version = header.formatVersion, version >= 1 else { throw .damaged }
        guard version <= HealthBackup.currentFormatVersion else { throw .newerVersion(version) }

        do {
            var backup = try decoder(photos: version >= 2 ? photos : nil).decode(HealthBackup.self, from: data)
            // Re-saving an older file writes this app's version.
            backup.formatVersion = HealthBackup.currentFormatVersion
            return DecodedHealthBackup(backup: backup, formatVersion: version)
        } catch {
            throw .damaged
        }
    }

    /// Every photo in a file and its path in the archive, in record order:
    /// each food's thumbnail and panel, then each pending scan's front and
    /// panel. The file must encode the foods under the key `foods` and the
    /// scans under `pendingScans`, as a backup and a shared recipe do.
    struct PhotoFiles: Sendable {
        private(set) var files: [(path: String, data: Data)] = []
        /// Archive path by the photo field's JSON coding path, such as
        /// `foods/2/thumbnail`.
        private var paths: [String: String] = [:]

        init(foods: [HealthBackup.Food], pendingScans: [HealthBackup.PendingScan]? = nil) {
            let foodNames = Self.foodNames(foods)
            for (index, food) in foods.enumerated() {
                guard let name = foodNames[index] else { continue }
                if let thumbnail = food.thumbnail {
                    add("photos/\(name).jpg", thumbnail, field: "foods/\(index)/thumbnail")
                }
                if let panel = food.panelPhoto {
                    add("photos/\(name)-panel.jpg", panel, field: "foods/\(index)/panelPhoto")
                }
            }
            for (index, scan) in (pendingScans ?? []).enumerated() {
                if let front = scan.frontPhoto {
                    add("photos/scan-\(index + 1)-front.jpg", front, field: "pendingScans/\(index)/frontPhoto")
                }
                if let panel = scan.panelPhoto {
                    add("photos/scan-\(index + 1)-panel.jpg", panel, field: "pendingScans/\(index)/panelPhoto")
                }
            }
        }

        func path(at codingPath: [any CodingKey]) -> String? {
            paths[codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: "/")]
        }

        private mutating func add(_ path: String, _ data: Data, field: String) {
            files.append((path, data))
            paths[field] = path
        }

        /// The file name (without `.jpg`) for each food with a thumbnail or a
        /// panel photo, by index: `food-` and its `id` (the exporter's ids
        /// already start with `food-`) when that is safe in a file name and
        /// not already taken, or else `food-` and its 1-based position (with
        /// a suffix if an id took that). The panel is the name plus
        /// `-panel`, so a name is taken when either of its files would clash
        /// with another food's.
        private static func foodNames(_ foods: [HealthBackup.Food]) -> [Int: String] {
            let indices = foods.indices.filter { foods[$0].thumbnail != nil || foods[$0].panelPhoto != nil }
            var names: [Int: String] = [:]
            var taken: Set<String> = []
            func isFree(_ name: String) -> Bool {
                !taken.contains(name) && !taken.contains(name + "-panel")
            }
            func claim(_ name: String, for index: Int) {
                names[index] = name
                taken.insert(name)
                taken.insert(name + "-panel")
            }
            for index in indices {
                guard let id = foods[index].id, isSafe(id) else { continue }
                // The exporter's ids already read `food-12`.
                let name = id.hasPrefix("food-") ? id : "food-\(id)"
                guard isFree(name) else { continue }
                claim(name, for: index)
            }
            for index in indices where names[index] == nil {
                var name = "food-\(index + 1)"
                var suffix = 2
                while !isFree(name) {
                    name = "food-\(index + 1)-\(suffix)"
                    suffix += 1
                }
                claim(name, for: index)
            }
            return names
        }

        /// Only `[A-Za-z0-9._-]`, at most 100 characters.
        private static func isSafe(_ id: String) -> Bool {
            !id.isEmpty && id.utf8.count <= 100 && id.unicodeScalars.allSatisfy {
                ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || "._-".unicodeScalars.contains($0)
            }
        }
    }

    /// The marker and version at the top of every HealthTracker file.
    struct Header: Decodable {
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
