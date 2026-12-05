---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
  - file-formats
complexity_score: 5
execution_profile: "demanding"
---
# Format-neutral ZipArchive and CRC-32 in HealthCore

## Objective
Add a minimal zip writer and reader (`ZipArchive`) plus CRC-32 to HealthCore in `Sources/HealthCore/Archive/`, built on the existing pure-Swift `Deflate`, with no backup-specific code, so the backup codec (this plan) and plan 40's `.htrecipe` can both use it.

## Skills Required
swift, file-formats (PKWARE APPNOTE zip basics)

## Acceptance Criteria
- [x] `ZipArchive` writes ordered entries (name, bytes, stored or deflated) with a caller-supplied timestamp; output is deterministic (same input, same bytes).
- [x] Reading finds the end-of-central-directory record (searching back past a comment), walks the central directory, and returns entries by name, CRC-checked. Sizes and CRCs come from the central directory, so entries written with data descriptors read.
- [x] Stored and deflated entries, UTF-8 names, skipped extra fields and comments are supported. Encryption, other methods, Zip64, and sizes or offsets running past the data throw a damaged error. Nothing is extracted to disk.
- [x] CRC-32 (IEEE, table-driven) matches known vectors ("" is 0, "123456789" is 0xCBF43926).
- [x] Tests: round trip (including an empty entry and many entries), a flipped byte reads as damaged, a truncated file fails, CRC vectors, determinism.
- [x] `cd Packages/HealthCore && swift test` passes on Linux with no warnings. `unzip -t` and Python `zipfile.testzip()` accept a file the writer produced.

## Technical Requirements
Foundation only (Linux). No dependency. `Deflate` stays in `Barcodes/`.

## Input Dependencies
`Packages/HealthCore/Sources/HealthCore/Barcodes/Deflate.swift` (`Deflate.compress([UInt8]) -> [UInt8]`, `Deflate.decompress([UInt8]) throws -> [UInt8]`).

## Output Artifacts
`Sources/HealthCore/Archive/ZipArchive.swift`, `Sources/HealthCore/Archive/CRC32.swift`, `Tests/HealthCoreTests/ZipArchiveTests.swift`.

## Implementation Notes
<details>
Suggested public API (keep it small; plan 40 relies on it):

```swift
public enum ZipArchive {
    public struct Entry: Equatable, Sendable { public var name: String; public var data: Data; public var compressed: Bool }
    public enum ReadError: Error, Equatable, Sendable { case notAZip, damaged }
    /// Writes entries in order. `modified` sets every entry's DOS date/time (UTC); nil means 1980-01-01 00:00.
    public static func write(_ entries: [Entry], modified: Date?) -> Data
    /// Every file entry by name, CRC-checked. Directory entries (names ending in "/") are skipped.
    public static func read(_ data: Data) throws(ReadError) -> [String: Data]
    /// Starts with the local header signature PK\u{3}\u{4}.
    public static func isZip(_ data: Data) -> Bool
}
public enum CRC32 { public static func checksum(_ bytes: some Sequence<UInt8>) -> UInt32 }
```

Writer: local header (0x04034b50, version needed 20, flags 0x0800 for UTF-8, method 0 or 8, DOS time and date, CRC, sizes, name length, extra length 0), name, data. Central directory headers (0x02014b50, version made by 0x031E, needed 20, same fields, comment 0, disk 0, internal attrs 0, external attrs 0o100644 << 16, local header offset). End record (0x06054b50, counts, CD size and offset, comment length 0). Little-endian. DOS date from UTC components: (year-1980)<<9 | month<<5 | day; time: h<<11 | m<<5 | s/2. Years before 1980 clamp to 1980-01-01.

Reader: search for the end record from count-22 back at most 65535+22 bytes. Refuse multi-disk, and 0xFFFF / 0xFFFFFFFF markers (Zip64). For each central header: bounds-check against data.count; flag bit 0 (encryption) is damaged; method 0 or 8 else damaged; read the local header at the offset, check its signature, skip its own name and extra lengths (they may differ from the central ones); slice compressed size bytes; inflate method 8 with Deflate.decompress; check uncompressed size and CRC. Duplicate names: first wins. Not a zip (no end record or no signature at start) is `.notAZip`; anything inconsistent is `.damaged`. Use typed throws; keep it warning-free.

Manual check: write a sample to /tmp from a scratch test and run `unzip -t` and `python3 -I -c 'import zipfile,sys; print(zipfile.ZipFile(sys.argv[1]).testzip())'`.

Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions; don't test framework behaviour; combine related scenarios.
</details>
