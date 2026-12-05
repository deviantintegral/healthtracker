import Foundation

/// Reads a CSV file (RFC 4180, like `CSVTable`) record by record from
/// chunks, so a file too large to hold in memory (FoodData Central's 1.5 GB
/// `food_nutrient.csv`) streams through. A UTF-8 byte-order mark is
/// ignored.
public enum CSVStream {
    /// The next chunk of the file, or `nil` (or an empty chunk) at its end.
    public typealias Chunks = () throws -> Data?

    /// One record's fields, unescaped. Fields are decoded only when read.
    public struct Record {
        fileprivate var bytes: [UInt8] = []
        fileprivate var ends: [Int] = []

        public var count: Int { ends.count }

        /// The field's text, or "" past the end of the record.
        public subscript(index: Int) -> String {
            guard index < ends.count else { return "" }
            let start = index == 0 ? 0 : ends[index - 1]
            return String(decoding: bytes[start..<ends[index]], as: UTF8.self)
        }

        /// The field as a plain non-negative integer, without making a
        /// string.
        public func integer(_ index: Int) -> Int? {
            guard index < ends.count else { return nil }
            let start = index == 0 ? 0 : ends[index - 1]
            guard start < ends[index] else { return nil }
            var value = 0
            for byte in bytes[start..<ends[index]] {
                guard byte >= 0x30, byte <= 0x39 else { return nil }
                value = value * 10 + Int(byte - 0x30)
            }
            return value
        }
    }

    /// Calls `body` with each record after the header row, and the
    /// indices of the `columns` it names.
    ///
    /// - Throws: `SourceError.missingColumn` when the header lacks one.
    public static func read(_ chunks: Chunks, columns: [String], _ body: (_ record: Record, _ columns: [Int]) throws -> Void) throws {
        var record = Record()
        var indices: [Int]?
        var inQuotes = false
        /// A quote inside a quoted field: either the end of the field or
        /// the first of a doubled quote.
        var pendingQuote = false
        var fieldHasContent = false

        func endField() {
            record.ends.append(record.bytes.count)
            fieldHasContent = false
        }
        func endRecord() throws {
            endField()
            defer {
                record.bytes.removeAll(keepingCapacity: true)
                record.ends.removeAll(keepingCapacity: true)
            }
            // A blank line has one empty field.
            if record.ends.count == 1, record.bytes.isEmpty { return }
            if let indices {
                try body(record, indices)
            } else {
                let names = (0..<record.count).map { record[$0] }
                indices = try columns.map { column in
                    guard let index = names.firstIndex(of: column) else { throw SourceError.missingColumn(column) }
                    return index
                }
            }
        }

        func consume(_ bytes: [UInt8]) throws {
            for byte in bytes {
                if pendingQuote {
                    pendingQuote = false
                    if byte == 0x22 {
                        record.bytes.append(0x22)
                        continue
                    }
                    inQuotes = false
                }
                if inQuotes {
                    if byte == 0x22 {
                        pendingQuote = true
                    } else {
                        record.bytes.append(byte)
                    }
                    continue
                }
                switch byte {
                case 0x22:
                    inQuotes = true
                    fieldHasContent = true
                case 0x2C:
                    endField()
                case 0x0D:
                    break
                case 0x0A:
                    try endRecord()
                default:
                    record.bytes.append(byte)
                    fieldHasContent = true
                }
            }
        }

        // The first bytes wait until the byte-order mark can be checked.
        let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
        var head: [UInt8]? = []
        while let chunk = try chunks(), !chunk.isEmpty {
            guard var held = head else {
                try consume([UInt8](chunk))
                continue
            }
            held += chunk
            if held.count < byteOrderMark.count {
                head = held
                continue
            }
            head = nil
            try consume(held.starts(with: byteOrderMark) ? Array(held.dropFirst(byteOrderMark.count)) : held)
        }
        if let held = head { try consume(held) }
        if !record.bytes.isEmpty || !record.ends.isEmpty || fieldHasContent {
            try endRecord()
        }
    }

    /// Chunks of an in-memory file, for tests.
    public static func chunks(of data: Data, size: Int = 1 << 20) -> Chunks {
        var offset = data.startIndex
        return {
            guard offset < data.endIndex else { return nil }
            let end = min(offset + size, data.endIndex)
            defer { offset = end }
            return data.subdata(in: offset..<end)
        }
    }
}
