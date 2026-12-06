/// Raw DEFLATE (RFC 1951), in Swift so it works the same on Linux and Apple
/// platforms without a dependency.
///
/// The large bundled barcode file is stored as DEFLATE blocks
/// (`BarcodeCatalogue` format 2): the app decompresses one block per
/// lookup, and the generator compresses them. The compressor is
/// deterministic: the same input always gives the same bytes on every
/// platform, so a regenerated file shows no diff. Any standard inflater
/// (zlib with `wbits = -15`) reads its output.
public enum Deflate {
    public struct DataError: Error, Equatable {
        public var reason: String
    }

    // MARK: Shared tables (RFC 1951 section 3.2.5)

    static let lengthBase: [Int] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    static let lengthExtra: [Int] = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    static let distanceBase: [Int] = [
        1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073,
        4097, 6145, 8193, 12289, 16385, 24577,
    ]
    static let distanceExtra: [Int] = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
    /// The order code length code lengths are sent in.
    static let codeLengthOrder: [Int] = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
    static let maxBits = 15
    static let windowSize = 32768

    // MARK: Decompression

    /// The bytes `data` decompresses to. Throws if they would be more than
    /// `limit` bytes, so a small hostile stream can't use up memory.
    public static func decompress(_ data: [UInt8], limit: Int = .max) throws -> [UInt8] {
        try data.withUnsafeBytes { try decompress($0, limit: limit) }
    }

    /// The bytes a raw DEFLATE stream decompresses to. Bytes after the
    /// final block are ignored. Throws if the output would be more than
    /// `limit` bytes.
    public static func decompress(_ input: UnsafeRawBufferPointer, limit: Int = .max) throws -> [UInt8] {
        var reader = BitReader(input: input)
        var output: [UInt8] = []
        output.reserveCapacity(min(input.count * 8, limit))
        var isFinal = false
        while !isFinal {
            isFinal = try reader.bits(1) == 1
            switch try reader.bits(2) {
            case 0:
                try storedBlock(&reader, into: &output, limit: limit)
            case 1:
                try codes(&reader, literals: fixedLiterals, distances: fixedDistances, into: &output, limit: limit)
            case 2:
                let (literals, distances) = try dynamicTables(&reader)
                try codes(&reader, literals: literals, distances: distances, into: &output, limit: limit)
            default:
                throw DataError(reason: "invalid block type")
            }
        }
        return output
    }

    struct BitReader {
        let input: UnsafeRawBufferPointer
        var position = 0
        var buffer: UInt64 = 0
        var count = 0

        init(input: UnsafeRawBufferPointer) {
            self.input = input
        }

        mutating func bits(_ needed: Int) throws -> Int {
            while count < needed {
                guard position < input.count else { throw DataError(reason: "unexpected end of data") }
                buffer |= UInt64(input[position]) << UInt64(count)
                position += 1
                count += 8
            }
            let value = Int(buffer & ((1 << UInt64(needed)) - 1))
            buffer >>= UInt64(needed)
            count -= needed
            return value
        }

        /// Drops the bits left in the current byte.
        mutating func alignToByte() {
            buffer = 0
            count = 0
        }
    }

    /// A canonical Huffman code for decoding: how many codes have each
    /// length, and the symbols ordered by code.
    struct Decoder {
        var counts = [Int](repeating: 0, count: maxBits + 1)
        var symbols: [Int]

        /// - Throws: when the lengths over-subscribe the code, or leave it
        ///   incomplete with more than one code (the one case RFC 1951
        ///   allows, a single distance code, is accepted). The fixed
        ///   distance code (30 codes of 5 bits) is incomplete by design.
        init(lengths: [Int], allowsIncomplete: Bool = false) throws {
            for length in lengths { counts[length] += 1 }
            symbols = [Int](repeating: 0, count: lengths.count)
            if counts[0] == lengths.count { return }
            var left = 1
            for length in 1...maxBits {
                left <<= 1
                left -= counts[length]
                guard left >= 0 else { throw DataError(reason: "over-subscribed code") }
            }
            if left > 0, !allowsIncomplete, lengths.count - counts[0] != 1 { throw DataError(reason: "incomplete code") }
            var offsets = [Int](repeating: 0, count: maxBits + 2)
            for length in 1...maxBits { offsets[length + 1] = offsets[length] + counts[length] }
            for (symbol, length) in lengths.enumerated() where length != 0 {
                symbols[offsets[length]] = symbol
                offsets[length] += 1
            }
        }

        func decode(_ reader: inout BitReader) throws -> Int {
            var code = 0
            var first = 0
            var index = 0
            for length in 1...maxBits {
                code |= try reader.bits(1)
                let count = counts[length]
                if code - first < count { return symbols[index + code - first] }
                index += count
                first = (first + count) << 1
                code <<= 1
            }
            throw DataError(reason: "invalid code")
        }
    }

    static let fixedLiteralLengths: [Int] = (0..<288).map { symbol in
        switch symbol {
        case 0..<144: 8
        case 144..<256: 9
        case 256..<280: 7
        default: 8
        }
    }

    static let fixedLiterals = try! Decoder(lengths: fixedLiteralLengths)
    static let fixedDistances = try! Decoder(lengths: [Int](repeating: 5, count: 30), allowsIncomplete: true)

    static func storedBlock(_ reader: inout BitReader, into output: inout [UInt8], limit: Int) throws {
        reader.alignToByte()
        let length = try reader.bits(16)
        let complement = try reader.bits(16)
        guard length == ~complement & 0xFFFF else { throw DataError(reason: "stored length mismatch") }
        guard reader.position + length <= reader.input.count else { throw DataError(reason: "unexpected end of data") }
        guard length <= limit - output.count else { throw DataError(reason: "output over the limit") }
        output.append(contentsOf: reader.input[reader.position..<reader.position + length])
        reader.position += length
    }

    static func dynamicTables(_ reader: inout BitReader) throws -> (Decoder, Decoder) {
        let literalCount = try reader.bits(5) + 257
        let distanceCount = try reader.bits(5) + 1
        let codeLengthCount = try reader.bits(4) + 4
        guard literalCount <= 286, distanceCount <= 30 else { throw DataError(reason: "too many codes") }
        var codeLengthLengths = [Int](repeating: 0, count: 19)
        for index in 0..<codeLengthCount {
            codeLengthLengths[codeLengthOrder[index]] = try reader.bits(3)
        }
        let codeLengths = try Decoder(lengths: codeLengthLengths)
        var lengths: [Int] = []
        lengths.reserveCapacity(literalCount + distanceCount)
        while lengths.count < literalCount + distanceCount {
            let symbol = try codeLengths.decode(&reader)
            switch symbol {
            case 0..<16:
                lengths.append(symbol)
            case 16:
                guard let previous = lengths.last else { throw DataError(reason: "repeat with no length") }
                lengths += repeatElement(previous, count: 3 + (try reader.bits(2)))
            case 17:
                lengths += repeatElement(0, count: 3 + (try reader.bits(3)))
            default:
                lengths += repeatElement(0, count: 11 + (try reader.bits(7)))
            }
        }
        guard lengths.count == literalCount + distanceCount else { throw DataError(reason: "too many lengths") }
        guard lengths[256] != 0 else { throw DataError(reason: "no end-of-block code") }
        return (
            try Decoder(lengths: Array(lengths[0..<literalCount])),
            try Decoder(lengths: Array(lengths[literalCount...]))
        )
    }

    static func codes(_ reader: inout BitReader, literals: Decoder, distances: Decoder, into output: inout [UInt8], limit: Int) throws {
        while true {
            let symbol = try literals.decode(&reader)
            if symbol < 256 {
                guard output.count < limit else { throw DataError(reason: "output over the limit") }
                output.append(UInt8(symbol))
            } else if symbol == 256 {
                return
            } else {
                let index = symbol - 257
                guard index < 29 else { throw DataError(reason: "invalid length code") }
                let length = lengthBase[index] + (try reader.bits(lengthExtra[index]))
                let distanceSymbol = try distances.decode(&reader)
                guard distanceSymbol < 30 else { throw DataError(reason: "invalid distance code") }
                let distance = distanceBase[distanceSymbol] + (try reader.bits(distanceExtra[distanceSymbol]))
                guard distance <= output.count else { throw DataError(reason: "distance too far back") }
                guard length <= limit - output.count else { throw DataError(reason: "output over the limit") }
                let start = output.count - distance
                for offset in 0..<length {
                    output.append(output[start + offset])
                }
            }
        }
    }

    // MARK: Compression

    /// `input` as raw DEFLATE: LZ77 matching over a 32 KiB window with one
    /// step of lazy matching, then dynamic Huffman blocks. Deterministic.
    public static func compress(_ input: [UInt8]) -> [UInt8] {
        var matcher = Matcher(input: input)
        let tokens = matcher.tokens()
        var writer = BitWriter()
        if tokens.isEmpty {
            // A final fixed-code block holding only end-of-block.
            writer.write(1, bits: 1)
            writer.write(1, bits: 2)
            writer.write(0, bits: 7)
            return writer.finish()
        }
        let blockSize = 1 << 15
        var start = 0
        while start < tokens.count {
            let end = min(start + blockSize, tokens.count)
            writeDynamicBlock(tokens[start..<end], isFinal: end == tokens.count, to: &writer)
            start = end
        }
        return writer.finish()
    }

    /// A literal byte (below 256), or a match packed as length << 16 |
    /// distance.
    typealias Token = UInt32

    static func lengthSymbolIndex(_ length: Int) -> Int { lengthSymbols[length] }

    /// The length code index (0...28) for each match length 3...258.
    static let lengthSymbols: [Int] = {
        var table = [Int](repeating: 0, count: 259)
        for index in 0..<28 {
            for length in lengthBase[index]..<min(lengthBase[index] + (1 << lengthExtra[index]), 258) {
                table[length] = index
            }
        }
        table[258] = 28
        return table
    }()

    static func distanceSymbol(_ distance: Int) -> Int {
        var symbol = 29
        while distanceBase[symbol] > distance { symbol -= 1 }
        return symbol
    }

    /// Finds the LZ77 matches.
    struct Matcher {
        let input: [UInt8]
        static let hashBits = 15
        static let maxChain = 256
        static let minMatch = 3
        static let maxMatch = 258

        var head: [Int32]
        var previous: [Int32]

        init(input: [UInt8]) {
            self.input = input
            head = [Int32](repeating: -1, count: 1 << Self.hashBits)
            previous = [Int32](repeating: -1, count: Deflate.windowSize)
        }

        func hash(_ position: Int) -> Int {
            (Int(input[position]) << 10 ^ Int(input[position + 1]) << 5 ^ Int(input[position + 2])) & ((1 << Self.hashBits) - 1)
        }

        mutating func insert(_ position: Int) {
            guard position + Self.minMatch <= input.count else { return }
            let key = hash(position)
            previous[position & (Deflate.windowSize - 1)] = head[key]
            head[key] = Int32(position)
        }

        /// The longest earlier match for `position`, among positions
        /// already inserted.
        func longestMatch(at position: Int) -> (length: Int, distance: Int) {
            guard position + Self.minMatch <= input.count else { return (0, 0) }
            let limit = min(Self.maxMatch, input.count - position)
            var best = (length: 0, distance: 0)
            var candidate = Int(head[hash(position)])
            var chain = Self.maxChain
            input.withUnsafeBufferPointer { bytes in
                while candidate >= 0, chain > 0 {
                    let distance = position - candidate
                    if distance > Deflate.windowSize { break }
                    if best.length == 0 || bytes[candidate + best.length] == bytes[position + best.length] {
                        var length = 0
                        while length < limit, bytes[candidate + length] == bytes[position + length] { length += 1 }
                        if length > best.length {
                            best = (length, distance)
                            if length == limit { break }
                        }
                    }
                    let next = Int(previous[candidate & (Deflate.windowSize - 1)])
                    // Older entries in the ring buffer can be overwritten
                    // by newer positions: stop when the chain stops going
                    // back in time.
                    if next >= candidate { break }
                    candidate = next
                    chain -= 1
                }
            }
            return best.length >= Self.minMatch ? best : (0, 0)
        }

        mutating func tokens() -> [Token] {
            var tokens: [Token] = []
            tokens.reserveCapacity(input.count / 3)
            var position = 0
            while position < input.count {
                let match = longestMatch(at: position)
                insert(position)
                if match.length > 0, match.length < Self.maxMatch {
                    // One step of lazy matching: a longer match at the
                    // next byte wins over this one.
                    let next = longestMatch(at: position + 1)
                    if next.length > match.length {
                        tokens.append(Token(input[position]))
                        position += 1
                        continue
                    }
                }
                if match.length > 0 {
                    tokens.append(Token(match.length) << 16 | Token(match.distance))
                    for skipped in position + 1..<position + match.length { insert(skipped) }
                    position += match.length
                } else {
                    tokens.append(Token(input[position]))
                    position += 1
                }
            }
            return tokens
        }
    }

    struct BitWriter {
        var bytes: [UInt8] = []
        var buffer: UInt64 = 0
        var count = 0

        mutating func write(_ value: Int, bits: Int) {
            buffer |= UInt64(value) << UInt64(count)
            count += bits
            while count >= 8 {
                bytes.append(UInt8(truncatingIfNeeded: buffer))
                buffer >>= 8
                count -= 8
            }
        }

        /// Huffman codes are packed starting from their most significant
        /// bit.
        mutating func write(code: Int, length: Int) {
            var reversed = 0
            for bit in 0..<length where code & (1 << bit) != 0 {
                reversed |= 1 << (length - 1 - bit)
            }
            write(reversed, bits: length)
        }

        mutating func finish() -> [UInt8] {
            if count > 0 { bytes.append(UInt8(truncatingIfNeeded: buffer)) }
            buffer = 0
            count = 0
            return bytes
        }
    }

    static func writeDynamicBlock(_ tokens: ArraySlice<Token>, isFinal: Bool, to writer: inout BitWriter) {
        var literalFrequencies = [Int](repeating: 0, count: 286)
        var distanceFrequencies = [Int](repeating: 0, count: 30)
        for token in tokens {
            if token < 256 {
                literalFrequencies[Int(token)] += 1
            } else {
                literalFrequencies[257 + lengthSymbolIndex(Int(token >> 16))] += 1
                distanceFrequencies[distanceSymbol(Int(token & 0xFFFF))] += 1
            }
        }
        literalFrequencies[256] = 1
        let literalLengths = codeLengths(for: literalFrequencies, limit: maxBits)
        let distanceLengths = codeLengths(for: distanceFrequencies, limit: maxBits)
        let literalCount = max(257, (literalLengths.lastIndex { $0 != 0 } ?? 0) + 1)
        let distanceCount = max(1, (distanceLengths.lastIndex { $0 != 0 } ?? 0) + 1)

        // The two code lengths sequences, run-length encoded.
        let runs = runLengthEncode(Array(literalLengths[0..<literalCount]) + Array(distanceLengths[0..<distanceCount]))
        var codeLengthFrequencies = [Int](repeating: 0, count: 19)
        for run in runs { codeLengthFrequencies[run.symbol] += 1 }
        let codeLengthLengths = codeLengths(for: codeLengthFrequencies, limit: 7)
        var codeLengthCount = 19
        while codeLengthCount > 4, codeLengthLengths[codeLengthOrder[codeLengthCount - 1]] == 0 { codeLengthCount -= 1 }

        writer.write(isFinal ? 1 : 0, bits: 1)
        writer.write(2, bits: 2)
        writer.write(literalCount - 257, bits: 5)
        writer.write(distanceCount - 1, bits: 5)
        writer.write(codeLengthCount - 4, bits: 4)
        for index in 0..<codeLengthCount {
            writer.write(codeLengthLengths[codeLengthOrder[index]], bits: 3)
        }
        let codeLengthCodes = canonicalCodes(codeLengthLengths)
        for run in runs {
            writer.write(code: codeLengthCodes[run.symbol], length: codeLengthLengths[run.symbol])
            switch run.symbol {
            case 16: writer.write(run.extra, bits: 2)
            case 17: writer.write(run.extra, bits: 3)
            case 18: writer.write(run.extra, bits: 7)
            default: break
            }
        }

        let literalCodes = canonicalCodes(literalLengths)
        let distanceCodes = canonicalCodes(distanceLengths)
        for token in tokens {
            if token < 256 {
                writer.write(code: literalCodes[Int(token)], length: literalLengths[Int(token)])
            } else {
                let length = Int(token >> 16)
                let distance = Int(token & 0xFFFF)
                let lengthIndex = lengthSymbolIndex(length)
                writer.write(code: literalCodes[257 + lengthIndex], length: literalLengths[257 + lengthIndex])
                writer.write(length - lengthBase[lengthIndex], bits: lengthExtra[lengthIndex])
                let distanceIndex = distanceSymbol(distance)
                writer.write(code: distanceCodes[distanceIndex], length: distanceLengths[distanceIndex])
                writer.write(distance - distanceBase[distanceIndex], bits: distanceExtra[distanceIndex])
            }
        }
        writer.write(code: literalCodes[256], length: literalLengths[256])
    }

    /// Code length codes: a length (0...15), or 16 (repeat the previous
    /// 3–6 times), 17 (3–10 zeros) or 18 (11–138 zeros) with extra bits.
    static func runLengthEncode(_ lengths: [Int]) -> [(symbol: Int, extra: Int)] {
        var runs: [(symbol: Int, extra: Int)] = []
        var index = 0
        while index < lengths.count {
            let length = lengths[index]
            var run = 1
            while index + run < lengths.count, lengths[index + run] == length { run += 1 }
            index += run
            if length == 0 {
                while run >= 11 {
                    let count = min(run, 138)
                    runs.append((18, count - 11))
                    run -= count
                }
                if run >= 3 {
                    runs.append((17, run - 3))
                    run = 0
                }
            } else {
                runs.append((length, 0))
                run -= 1
                while run >= 3 {
                    let count = min(run, 6)
                    runs.append((16, count - 3))
                    run -= count
                }
            }
            for _ in 0..<run { runs.append((length, 0)) }
        }
        return runs
    }

    /// Huffman code lengths of at most `limit` bits. At least two symbols
    /// get codes, so the code is complete (as zlib does). Ties are broken
    /// by symbol, so the result is deterministic. When the tree is too
    /// deep, frequencies are halved (keeping every used symbol) and the
    /// tree rebuilt.
    static func codeLengths(for frequencies: [Int], limit: Int) -> [Int] {
        var weights = frequencies
        var used = weights.indices.filter { weights[$0] > 0 }
        for symbol in weights.indices where used.count < 2 && weights[symbol] == 0 {
            weights[symbol] = 1
            used.append(symbol)
        }
        while true {
            let lengths = huffmanLengths(weights)
            if lengths.max() ?? 0 <= limit { return lengths }
            weights = weights.map { $0 == 0 ? 0 : max(1, $0 / 2) }
        }
    }

    /// Unlimited Huffman code lengths, built with two queues: the leaves
    /// sorted by (weight, symbol), and merged nodes in creation order.
    static func huffmanLengths(_ weights: [Int]) -> [Int] {
        let leaves = weights.indices.filter { weights[$0] > 0 }.sorted { (weights[$0], $0) < (weights[$1], $1) }
        var lengths = [Int](repeating: 0, count: weights.count)
        guard leaves.count > 1 else {
            for leaf in leaves { lengths[leaf] = 1 }
            return lengths
        }
        // Nodes 0..<leaves.count are the leaves; merged nodes follow.
        var nodeWeights = leaves.map { weights[$0] }
        var parents = [Int](repeating: -1, count: leaves.count * 2 - 1)
        var nextLeaf = 0
        var nextMerged = leaves.count
        func takeSmallest() -> Int {
            if nextLeaf < leaves.count, nextMerged >= nodeWeights.count || nodeWeights[nextLeaf] <= nodeWeights[nextMerged] {
                nextLeaf += 1
                return nextLeaf - 1
            }
            nextMerged += 1
            return nextMerged - 1
        }
        while nodeWeights.count < parents.count {
            let first = takeSmallest()
            let second = takeSmallest()
            parents[first] = nodeWeights.count
            parents[second] = nodeWeights.count
            nodeWeights.append(nodeWeights[first] + nodeWeights[second])
        }
        var depths = [Int](repeating: 0, count: parents.count)
        for node in stride(from: parents.count - 2, through: 0, by: -1) {
            depths[node] = depths[parents[node]] + 1
        }
        for (index, leaf) in leaves.enumerated() { lengths[leaf] = depths[index] }
        return lengths
    }

    /// Canonical codes for `lengths` (RFC 1951 section 3.2.2).
    static func canonicalCodes(_ lengths: [Int]) -> [Int] {
        var counts = [Int](repeating: 0, count: maxBits + 1)
        for length in lengths where length > 0 { counts[length] += 1 }
        var next = [Int](repeating: 0, count: maxBits + 2)
        var code = 0
        for bits in 1...maxBits {
            code = (code + counts[bits - 1]) << 1
            next[bits] = code
        }
        return lengths.map { length in
            guard length > 0 else { return 0 }
            defer { next[length] += 1 }
            return next[length]
        }
    }
}
