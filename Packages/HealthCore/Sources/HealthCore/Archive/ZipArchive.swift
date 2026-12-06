import Foundation

/// A minimal zip writer and reader (PKWARE APPNOTE), in Swift on top of
/// `Deflate`, so it works the same on Linux and Apple platforms without a
/// dependency.
///
/// It knows nothing about what the files hold: the backup codec and the
/// recipe file each decide their own entry names.
///
/// - Writing: entries in the given order, stored or deflated, with UTF-8
///   names and one caller-supplied timestamp, so the same entries always
///   give the same bytes.
/// - Reading: stored and deflated entries, data descriptors (sizes and
///   CRCs come from the central directory), extra fields and comments
///   (skipped). Encryption, other compression methods, multi-disk archives
///   and Zip64 are refused as damaged. Every entry's CRC-32 is checked.
///   Entries are only returned in memory, never extracted to disk.
public enum ZipArchive {
    public struct Entry: Equatable, Sendable {
        /// The path within the archive, with "/" between folders.
        public var name: String
        public var data: Data
        /// Whether to deflate the bytes (method 8) rather than store them.
        public var compressed: Bool

        public init(name: String, data: Data, compressed: Bool) {
            self.name = name
            self.data = data
            self.compressed = compressed
        }
    }

    public enum ReadError: Error, Equatable, Sendable {
        /// No zip signature at the start, or no end-of-central-directory record.
        case notAZip
        /// A zip whose contents are inconsistent, truncated or unsupported.
        case damaged
    }

    public enum WriteError: Error, Equatable, Sendable {
        /// An entry, the archive or the entry count is past what a zip
        /// without Zip64 can hold (4 GB, 65,535 entries or a 64 KB name).
        case tooLarge
    }

    private static let localSignature: UInt32 = 0x0403_4B50
    private static let centralSignature: UInt32 = 0x0201_4B50
    private static let endSignature: UInt32 = 0x0605_4B50
    private static let localHeaderSize = 30
    private static let centralHeaderSize = 46
    private static let endRecordSize = 22
    /// General purpose flag bit 11: the name is UTF-8.
    private static let utf8Flag: UInt16 = 0x0800
    private static let versionNeeded: UInt16 = 20
    /// Unix (3) in the high byte, APPNOTE version 3.0 in the low byte.
    private static let versionMadeBy: UInt16 = 0x031E
    /// A regular file with mode 0644, in the Unix high half.
    private static let externalAttributes: UInt32 = 0o100644 << 16

    // MARK: Writing

    /// Writes `entries` in order. `modified` sets every entry's DOS date
    /// and time (UTC); nil, or a date before 1980, means 1980-01-01 00:00.
    /// Throws rather than write an archive no reader could open.
    public static func write(_ entries: [Entry], modified: Date?) throws(WriteError) -> Data {
        guard entries.count <= Int(UInt16.max) else { throw .tooLarge }
        let (time, date) = dosDateTime(modified)
        var output: [UInt8] = []
        var central: [UInt8] = []
        for entry in entries {
            let name = Array(entry.name.utf8)
            let raw = [UInt8](entry.data)
            let payload = entry.compressed ? Deflate.compress(raw) : raw
            let crc = CRC32.checksum(raw)
            let offset = try fit32(output.count)
            let compressedSize = try fit32(payload.count)
            let size = try fit32(raw.count)
            guard name.count <= Int(UInt16.max) else { throw .tooLarge }
            let method: UInt16 = entry.compressed ? 8 : 0

            output.append(le32: localSignature)
            output.append(le16: versionNeeded)
            output.append(le16: utf8Flag)
            output.append(le16: method)
            output.append(le16: time)
            output.append(le16: date)
            output.append(le32: crc)
            output.append(le32: compressedSize)
            output.append(le32: size)
            output.append(le16: UInt16(truncatingIfNeeded: name.count))
            output.append(le16: 0) // extra field length
            output += name
            output += payload

            central.append(le32: centralSignature)
            central.append(le16: versionMadeBy)
            central.append(le16: versionNeeded)
            central.append(le16: utf8Flag)
            central.append(le16: method)
            central.append(le16: time)
            central.append(le16: date)
            central.append(le32: crc)
            central.append(le32: compressedSize)
            central.append(le32: size)
            central.append(le16: UInt16(truncatingIfNeeded: name.count))
            central.append(le16: 0) // extra field length
            central.append(le16: 0) // comment length
            central.append(le16: 0) // disk number start
            central.append(le16: 0) // internal attributes
            central.append(le32: externalAttributes)
            central.append(le32: offset)
            central += name
        }
        let centralOffset = try fit32(output.count)
        let centralSize = try fit32(central.count)
        output += central
        output.append(le32: endSignature)
        output.append(le16: 0) // this disk
        output.append(le16: 0) // disk with the central directory
        output.append(le16: UInt16(truncatingIfNeeded: entries.count))
        output.append(le16: UInt16(truncatingIfNeeded: entries.count))
        output.append(le32: centralSize)
        output.append(le32: centralOffset)
        output.append(le16: 0) // comment length
        return Data(output)
    }

    /// `value` as a 32-bit field, or `tooLarge` (Zip64 isn't written).
    private static func fit32(_ value: Int) throws(WriteError) -> UInt32 {
        guard let field = UInt32(exactly: value), field != .max else { throw .tooLarge }
        return field
    }

    /// The DOS time and date fields for `date` in UTC, clamped to the zip
    /// epoch (1980-01-01 00:00) and to the last year DOS dates can hold.
    static func dosDateTime(_ date: Date?) -> (time: UInt16, date: UInt16) {
        let epoch: (UInt16, UInt16) = (0, 1 << 5 | 1)
        guard let date else { return epoch }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? TimeZone(secondsFromGMT: 0) ?? calendar.timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day, year >= 1980 else { return epoch }
        guard year <= 2107 else { return (UInt16(23 << 11 | 59 << 5 | 29), UInt16(127 << 9 | 12 << 5 | 31)) }
        let time = (parts.hour ?? 0) << 11 | (parts.minute ?? 0) << 5 | (parts.second ?? 0) / 2
        return (UInt16(time), UInt16((year - 1980) << 9 | month << 5 | day))
    }

    // MARK: Reading

    /// Starts with the local header signature `PK\u{3}\u{4}`.
    public static func isZip(_ data: Data) -> Bool {
        data.count >= 4 && data.prefix(4).elementsEqual([0x50, 0x4B, 0x03, 0x04])
    }

    /// The names of the file entries, in directory order, read from the
    /// central directory without inflating anything: a cheap way to tell
    /// what kind of archive a file is.
    public static func entryNames(_ data: Data) throws(ReadError) -> [String] {
        try centralDirectory([UInt8](data)).records.map(\.name)
    }

    /// Every file entry by name, CRC-checked. Directory entries (names
    /// ending in "/") are skipped. When a name appears twice, the first
    /// entry wins.
    ///
    /// - Parameter maximumTotalSize: when set, an archive whose entries
    ///   declare more than this many bytes in all is refused as damaged
    ///   before anything is inflated, so a small file can't expand into
    ///   gigabytes (each entry is already bounded by its declared size).
    public static func read(_ data: Data, maximumTotalSize: Int? = nil) throws(ReadError) -> [String: Data] {
        let bytes = [UInt8](data)
        let directory = try centralDirectory(bytes)
        if let maximumTotalSize {
            let total = directory.records.reduce(0) { $0 + $1.size }
            guard total <= maximumTotalSize else { throw .damaged }
        }
        var entries: [String: Data] = [:]
        for record in directory.records where entries[record.name] == nil {
            let content = try entryData(
                bytes, localOffset: record.localOffset, compressedSize: record.compressedSize, size: record.size,
                limit: directory.offset, method: record.method
            )
            guard content.count == record.size, CRC32.checksum(content) == record.crc else { throw .damaged }
            entries[record.name] = Data(content)
        }
        return entries
    }

    /// One file entry's central directory record.
    private struct CentralRecord {
        var name: String
        var method: UInt16
        var crc: UInt32
        var compressedSize: Int
        var size: Int
        var localOffset: Int
    }

    /// The file entries' records (directories and repeated names left out,
    /// the first of a name kept) and where the central directory starts.
    private static func centralDirectory(_ bytes: [UInt8]) throws(ReadError) -> (records: [CentralRecord], offset: Int) {
        let data = Data(bytes.prefix(4))
        // An archive with no entries is only an end record.
        let startsLikeAZip = isZip(data) || (bytes.count >= 4 && bytes.le32(0) == endSignature)
        guard startsLikeAZip, let end = endRecordOffset(bytes) else { throw .notAZip }

        let thisDisk = bytes.le16(end + 4)
        let centralDisk = bytes.le16(end + 6)
        let diskEntries = bytes.le16(end + 8)
        let totalEntries = bytes.le16(end + 10)
        let centralSize = bytes.le32(end + 12)
        let centralOffset = bytes.le32(end + 16)
        guard thisDisk == 0, centralDisk == 0, diskEntries == totalEntries else { throw .damaged }
        guard totalEntries != 0xFFFF, centralSize != 0xFFFF_FFFF, centralOffset != 0xFFFF_FFFF else { throw .damaged }
        guard Int(centralOffset) + Int(centralSize) <= end else { throw .damaged }

        var records: [CentralRecord] = []
        var names: Set<String> = []
        var position = Int(centralOffset)
        for _ in 0..<Int(totalEntries) {
            guard position + centralHeaderSize <= end, bytes.le32(position) == centralSignature else { throw .damaged }
            let flags = bytes.le16(position + 8)
            let method = bytes.le16(position + 10)
            let crc = bytes.le32(position + 16)
            let compressedSize = bytes.le32(position + 20)
            let size = bytes.le32(position + 24)
            let nameLength = Int(bytes.le16(position + 28))
            let extraLength = Int(bytes.le16(position + 30))
            let commentLength = Int(bytes.le16(position + 32))
            let localOffset = bytes.le32(position + 42)
            let nameStart = position + centralHeaderSize
            position = nameStart + nameLength + extraLength + commentLength
            guard position <= end else { throw .damaged }
            guard compressedSize != 0xFFFF_FFFF, size != 0xFFFF_FFFF, localOffset != 0xFFFF_FFFF else { throw .damaged }
            guard flags & 0x0001 == 0, method == 0 || method == 8 else { throw .damaged }

            guard let name = String(bytes: bytes[nameStart..<nameStart + nameLength], encoding: .utf8) else { throw .damaged }
            // Skipped before inflating, so many directory records pointing
            // at one large entry can't make it inflate again and again.
            if name.hasSuffix("/") || !names.insert(name).inserted { continue }
            records.append(CentralRecord(
                name: name, method: method, crc: crc, compressedSize: Int(compressedSize), size: Int(size), localOffset: Int(localOffset)
            ))
        }
        return (records, Int(centralOffset))
    }

    /// The bytes of the entry whose local header starts at `localOffset`,
    /// inflated if needed. The local header's own name and extra lengths
    /// are used, as they may differ from the central directory's. Inflating
    /// stops past the declared `size`, so a small hostile entry can't use
    /// up memory.
    private static func entryData(
        _ bytes: [UInt8], localOffset: Int, compressedSize: Int, size: Int, limit: Int, method: UInt16
    ) throws(ReadError) -> [UInt8] {
        guard localOffset + localHeaderSize <= limit, bytes.le32(localOffset) == localSignature else { throw .damaged }
        let start = localOffset + localHeaderSize + Int(bytes.le16(localOffset + 26)) + Int(bytes.le16(localOffset + 28))
        guard start + compressedSize <= limit else { throw .damaged }
        let payload = Array(bytes[start..<start + compressedSize])
        guard method == 8 else { return payload }
        do {
            return try Deflate.decompress(payload, limit: size)
        } catch {
            throw .damaged
        }
    }

    /// The offset of the end-of-central-directory record, searching back
    /// from the end past a comment of up to 65,535 bytes. The record must
    /// account for exactly the bytes after it.
    private static func endRecordOffset(_ bytes: [UInt8]) -> Int? {
        guard bytes.count >= endRecordSize else { return nil }
        let last = bytes.count - endRecordSize
        let first = max(0, last - 0xFFFF)
        for offset in stride(from: last, through: first, by: -1) where bytes.le32(offset) == endSignature {
            if offset + endRecordSize + Int(bytes.le16(offset + 20)) == bytes.count {
                return offset
            }
        }
        return nil
    }
}

private extension [UInt8] {
    mutating func append(le16 value: UInt16) {
        append(UInt8(value & 0xFF))
        append(UInt8(value >> 8))
    }

    mutating func append(le32 value: UInt32) {
        for shift in stride(from: 0, to: 32, by: 8) {
            append(UInt8((value >> UInt32(shift)) & 0xFF))
        }
    }

    func le16(_ offset: Int) -> UInt16 {
        UInt16(self[offset]) | UInt16(self[offset + 1]) << 8
    }

    func le32(_ offset: Int) -> UInt32 {
        UInt32(self[offset]) | UInt32(self[offset + 1]) << 8 | UInt32(self[offset + 2]) << 16 | UInt32(self[offset + 3]) << 24
    }
}
