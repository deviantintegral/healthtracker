import Foundation
import Testing
@testable import HealthCore

@Suite("Zip archive")
struct ZipArchiveTests {
    private static let text = Data(String(repeating: "oats, honey and almonds\n", count: 200).utf8)
    private static let binary = Data((0..<1000).map { UInt8(($0 * 37 + $0 / 7) % 256) })

    private static let sample: [ZipArchive.Entry] = [
        ZipArchive.Entry(name: "backup.json", data: text, compressed: true),
        ZipArchive.Entry(name: "photos/crème brûlée.jpg", data: binary, compressed: false),
        ZipArchive.Entry(name: "empty.txt", data: Data(), compressed: true),
        ZipArchive.Entry(name: "empty-stored", data: Data(), compressed: false),
    ]

    @Test func crcMatchesTheStandardVectors() {
        #expect(CRC32.checksum([UInt8]()) == 0)
        #expect(CRC32.checksum(Array("123456789".utf8)) == 0xCBF4_3926)
        #expect(CRC32.checksum(Array("The quick brown fox jumps over the lazy dog".utf8)) == 0x414F_A339)
    }

    @Test func entriesRoundTripAndTheOutputIsDeterministic() throws {
        let modified = Date(timeIntervalSince1970: 1_764_936_000) // 2025-12-05 12:00 UTC
        let archive = try ZipArchive.write(Self.sample, modified: modified)
        #expect(ZipArchive.isZip(archive))
        #expect(!ZipArchive.isZip(Data("{\"format\":1}".utf8)))
        #expect(try archive == ZipArchive.write(Self.sample, modified: modified))
        #expect(try archive != ZipArchive.write(Self.sample, modified: nil))
        // Deflating shrinks the text entry.
        #expect(archive.count < Self.text.count)

        let entries = try ZipArchive.read(archive)
        #expect(entries.count == Self.sample.count)
        for entry in Self.sample {
            #expect(entries[entry.name] == entry.data)
        }

        let many = (0..<300).map { ZipArchive.Entry(name: "item-\($0).txt", data: Data("value \($0)".utf8), compressed: $0.isMultiple(of: 2)) }
        let manyRead = try ZipArchive.read(ZipArchive.write(many, modified: nil))
        #expect(manyRead.count == 300)
        #expect(manyRead["item-299.txt"] == Data("value 299".utf8))
        #expect(try ZipArchive.read(ZipArchive.write([], modified: nil)).isEmpty)
    }

    /// The DOS timestamp in the headers: 2025-12-05 12:00:00 UTC, and the
    /// zip epoch when there is no date or it comes before 1980.
    @Test func timestampsAreWrittenAsDOSDateAndTime() throws {
        func dosFields(_ archive: Data) -> (time: UInt16, date: UInt16) {
            let bytes = [UInt8](archive)
            return (UInt16(bytes[10]) | UInt16(bytes[11]) << 8, UInt16(bytes[12]) | UInt16(bytes[13]) << 8)
        }
        let entry = [ZipArchive.Entry(name: "a", data: Data("a".utf8), compressed: false)]
        let dated = dosFields(try ZipArchive.write(entry, modified: Date(timeIntervalSince1970: 1_764_936_000)))
        #expect(dated.date == UInt16((2025 - 1980) << 9 | 12 << 5 | 5))
        #expect(dated.time == UInt16(12 << 11))
        let epoch = dosFields(try ZipArchive.write(entry, modified: nil))
        #expect(epoch.date == UInt16(1 << 5 | 1))
        #expect(epoch.time == 0)
        let early = dosFields(try ZipArchive.write(entry, modified: Date(timeIntervalSince1970: 0)))
        #expect(early.date == epoch.date && early.time == epoch.time)
    }

    @Test func damagedAndTruncatedArchivesAreRefused() throws {
        let archive = try ZipArchive.write(Self.sample, modified: nil)
        let bytes = [UInt8](archive)

        // A flipped byte inside the stored photo fails its CRC.
        let photoStart = try #require(archive.range(of: Data("photos/crème brûlée.jpg".utf8))).upperBound
        var flipped = bytes
        flipped[photoStart + 10] ^= 0xFF
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(flipped)) }

        // A flipped byte inside the deflated text fails to inflate or check.
        var flippedText = bytes
        flippedText[30 + "backup.json".utf8.count + 5] ^= 0x55
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(flippedText)) }

        // Cut off before the end record: no longer a zip.
        #expect(throws: ZipArchive.ReadError.notAZip) { try ZipArchive.read(Data(bytes.prefix(bytes.count - 30))) }
        // Bytes missing from the middle: the directory points past the data.
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(bytes.prefix(100) + bytes.dropFirst(140))) }
        #expect(throws: ZipArchive.ReadError.notAZip) { try ZipArchive.read(Data()) }
        #expect(throws: ZipArchive.ReadError.notAZip) { try ZipArchive.read(Data("not a zip at all, just some text".utf8)) }
    }

    /// An entry that inflates past its declared size stops inflating there,
    /// so a small hostile file can't use up memory.
    @Test func inflatingStopsAtTheDeclaredSize() throws {
        let zeros = ZipArchive.Entry(name: "zeros.bin", data: Data(count: 1_000_000), compressed: true)
        var archive = [UInt8](try ZipArchive.write([zeros], modified: nil))
        let central = archive.count - 22 - (46 + "zeros.bin".utf8.count)
        // Declare 1,000 bytes in both headers; the CRC no longer matters.
        for header in [18, central + 20] {
            archive.replaceSubrange((header + 4)..<(header + 8), with: [0xE8, 0x03, 0, 0])
        }
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(archive)) }
        #expect(throws: Deflate.DataError.self) { try Deflate.decompress(Deflate.compress([UInt8](repeating: 0, count: 5000)), limit: 4999) }
        #expect(try Deflate.decompress(Deflate.compress([UInt8](repeating: 0, count: 5000)), limit: 5000).count == 5000)
    }

    /// A caller can cap what all the entries expand to, checked before
    /// anything is inflated; listing names inflates nothing.
    @Test func theTotalSizeCanBeCappedAndNamesListedCheaply() throws {
        let entries = [
            ZipArchive.Entry(name: "a.bin", data: Data(count: 600), compressed: true),
            ZipArchive.Entry(name: "folder/b.bin", data: Data(count: 600), compressed: true),
        ]
        let archive = try ZipArchive.write(entries, modified: nil)
        #expect(try ZipArchive.entryNames(archive) == ["a.bin", "folder/b.bin"])
        #expect(try ZipArchive.read(archive, maximumTotalSize: 1200).count == 2)
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(archive, maximumTotalSize: 1199) }
    }

    @Test func entriesPastWhatAZipCanHoldAreRefused() {
        let tooMany = Array(repeating: ZipArchive.Entry(name: "a", data: Data(), compressed: false), count: 65_536)
        #expect(throws: ZipArchive.WriteError.tooLarge) { try ZipArchive.write(tooMany, modified: nil) }
    }

    @Test func unsupportedFeaturesReadAsDamaged() throws {
        let archive = [UInt8](try ZipArchive.write([ZipArchive.Entry(name: "a.txt", data: Data("hello".utf8), compressed: false)], modified: nil))
        let central = archive.count - 22 - (46 + 5)

        var encrypted = archive
        encrypted[central + 8] |= 0x01
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(encrypted)) }

        var bzip2 = archive
        bzip2[central + 10] = 12
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(bzip2)) }

        var zip64 = archive
        for offset in 20..<24 { zip64[central + offset] = 0xFF } // compressed size
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(zip64)) }

        var oversized = archive
        oversized[central + 20] = 200 // compressed size past the data
        #expect(throws: ZipArchive.ReadError.damaged) { try ZipArchive.read(Data(oversized)) }
    }

    /// Made by Info-ZIP `zip -r -fd -z`: a folder with directory entries,
    /// deflated entries written with data descriptors, extended-timestamp
    /// extra fields (longer in the local headers than in the central
    /// directory) and an archive comment.
    @Test func itReadsAnInfoZipArchive() throws {
        let url = try #require(Bundle.module.url(forResource: "infozip-folder", withExtension: "zip", subdirectory: "Fixtures"))
        let archive = try Data(contentsOf: url)
        let entries = try ZipArchive.read(archive)
        #expect(Set(entries.keys) == ["recipe/notes.txt", "recipe/photos/a.bin"])
        let notes = (0..<200).map { "line \($0): oats and honey\n" }.joined()
        #expect(entries["recipe/notes.txt"] == Data(notes.utf8))
        #expect(entries["recipe/photos/a.bin"] == Data((0...255).map { UInt8($0) }))
    }

    /// Writes a sample archive for checking with other tools, for example
    /// `unzip -t` or Python's `zipfile`:
    /// `ZIP_ARCHIVE_SAMPLE=/tmp/sample.zip swift test --filter ZipArchiveTests`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["ZIP_ARCHIVE_SAMPLE"] != nil))
    func writeASampleForOtherTools() throws {
        let path = try #require(ProcessInfo.processInfo.environment["ZIP_ARCHIVE_SAMPLE"])
        try ZipArchive.write(Self.sample, modified: Date(timeIntervalSince1970: 1_764_936_000)).write(to: URL(fileURLWithPath: path))
    }
}
