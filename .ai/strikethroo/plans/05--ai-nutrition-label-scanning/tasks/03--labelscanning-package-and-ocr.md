---
id: 3
group: "labelscanning"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swift
  - vision-ocr
complexity_score: 5
---
# LabelScanning package with Vision document OCR and the fixture metadata test

## Objective
Create the Apple-only `Packages/LabelScanning` package (depends on HealthCore; imports Vision, ImageIO, CoreGraphics and, from task 4, FoundationModels; never UI frameworks or networking), with on-device document OCR and the test that blocks GPS metadata in committed fixtures. Run its tests in CI.

## Skills Required
swift, vision-ocr.

## Acceptance Criteria
- [x] `Packages/LabelScanning/Package.swift` (tools 6.0, iOS/macOS 27) with a `LabelScanning` library and `LabelScanningTests`.
- [x] `DocumentReader.read(_ image: CGImage) async throws -> RecognizedPage` using `RecognizeDocumentsRequest` with automatic language detection (English and French): full transcript, lines ordered by text height (most prominent first), and table rows as cell strings.
- [x] `FixtureMetadataTests` reads every image under `LabelScanningEvaluation/Fixtures` with ImageIO and fails if any has a GPS dictionary; it also fails if no fixtures are found.
- [x] An OCR test reads one fixture panel and finds a nutrition keyword.
- [x] CI's macOS job runs `swift test --package-path Packages/LabelScanning`; `actionlint` passes.
- [x] `grep -rnE 'URLSession|import Network|SwiftUI|UIKit|AppKit' Packages/LabelScanning` prints nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Vision `RecognizeDocumentsRequest`, `DocumentObservation.Container` (`text.transcript`, `text.lines`, `tables[].rows[][].content.text.transcript`), ImageIO `CGImageSourceCopyPropertiesAtIndex` and `kCGImagePropertyGPSDictionary`.

## Input Dependencies
None.

## Output Artifacts
The package, `DocumentReader`, `RecognizedPage`, and image loading helpers (`CGImage` from a file URL or data) for tasks 4, 5 and 10.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Locate fixtures from `#filePath`, so `swift test --package-path` works from the repo root.
- Can't be built in the Linux VM; CI compiles and runs it.
- Add the CI step to the existing macOS job next to "Test HealthStore". Don't add jobs.
</details>
