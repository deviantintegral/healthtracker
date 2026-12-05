---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
  - compression-algorithms
complexity_score: 6
complexity_notes: "A pure-Swift DEFLATE encoder and decoder is the only way to compress the file reproducibly on Linux and Apple without a new dependency; it is one self-contained file with round-trip tests."
---
# Compressed barcode format and region-ordered lookup

## Objective
Let HealthCore read a large barcode file without decoding it whole: a format-2 file of DEFLATE-compressed blocks with a GTIN index, and make the lookup order explicit (the region's file first; regions without a file use the Canadian file first).

## Skills Required
swift, compression-algorithms

## Acceptance Criteria
- [ ] `Deflate.compress`/`decompress` (raw RFC 1951) round-trip empty, short, repetitive and random data, and the decoder reads stored, fixed and dynamic blocks.
- [ ] `BarcodeFileWriter.writeBlocks` output loads in `BarcodeCatalogue`, finds every product, and misses codes between and outside blocks. The same input gives the same bytes.
- [ ] `BarcodeCatalogue.product(for:region:in:)`: US searches US then CA, CA searches CA then US, FR searches CA then US; a code in both files resolves to the region's file; a code in neither is `nil`.
- [ ] `cd Packages/HealthCore && swift test` passes.

## Technical Requirements
Foundation only (Linux). No new dependency. Format 1 (`Barcodes-CA.jsonl`) is unchanged.

## Input Dependencies
Plan 32's `BarcodeCatalogue`, `BarcodeFileWriter`, `GTIN`.

## Output Artifacts
`Deflate.swift`, format 2 in `BarcodeCatalogue`/`BarcodeFileWriter`, `BarcodeCatalogue.searchOrder`.

## Implementation Notes
<details>
Layout of format 2: line 1 is the `BarcodeFileHeader` JSON (formatVersion 2, `blocks` count); then `blocks` index records of 18 bytes (14 ASCII digits of the block's first GTIN, UInt32 big-endian offset from the start of the block area); then the blocks, each a raw DEFLATE stream of plan 32's product lines sorted by GTIN. 256 products per block (about 85 KB inflated) measured 20.8 MB with zlib -9 against 19.6 MB for the whole file.

Encoder: LZ77 with hash chains (32 KiB window, lazy matching), dynamic Huffman blocks with length-limited codes; deterministic tie-breaking so output is byte-identical everywhere. Tests: meaningful only (round trip, format, lookup order), per the test philosophy: a few tests, mostly integration.
</details>
