---
id: 4
group: "skipped-photo-barcodes"
dependencies: [1, 2]
status: "pending"
created: 2026-12-08
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "Touches the background runner, both reviews and the test stub, but it's one behaviour (a skipped scan's barcode) and splitting it would leave half-wired states."
execution_profile: "demanding"
---
# Keep the barcode from a skipped scan's photos

## Objective
When a scan has no barcode, find one in its front or panel photo (front wins), keep it on the new food, and offer an existing food with that barcode first in Possible Duplicate, saving a new food without the barcode.

## Skills Required
SwiftUI, SwiftData through HealthStore helpers, Vision via the existing `BarcodeReader`.

## Acceptance Criteria
- [ ] Background (Foods): `PendingScanRunner`, when reading a scan with no barcode and no `food` (not a correction), checks the front and panel photos with `BarcodeReader.gtin(in:)`, chooses with task 1's front-wins function, and stores the result on the `PendingScan` (`barcode` digits) when it stores the reading. The undo/dismiss re-fetch rule in `run` is kept.
- [ ] Read now (Add Food): the read-now review checks the photos the same way (alongside plan 56's early work, not after it) and puts the barcode on the draft unless the sheet already has a scanned one.
- [ ] Both reviews (`PendingDraftReview` and the read-now `ScanReviewSheet`) pass the draft's barcode to `DuplicateMatcher` (task 1), so a food with that barcode is listed first in Possible Duplicate (say why, e.g. "Same barcode"). If the user saves a new food while another food has that barcode, the new food is saved without it (barcode stays on the existing food). Use Existing / Update Existing are unchanged.
- [ ] A barcode only in the bundled data is just kept; nothing bundled is shown or merged. Never look a barcode up over the network.
- [ ] Stub: the stubbed scanner reports a sample barcode for photos only when a UI test asks (e.g. `-stub-photo-barcode <digits>`), in stub code only; default behaviour unchanged.
- [ ] No schema, backup or HealthStore model change.
- [ ] macOS and iPhone builds succeed with no warnings on a Mac VM, and `swift test --package-path Packages/HealthStore` passes there if HealthStore changed; exit 75 = no VM, report it.

## Technical Requirements
`HealthTracker/Scanning/PendingScanRunner.swift`, `PendingScansSection.swift` (`PendingDraftReview`), `ScanReviewSheet.swift`, `PossibleDuplicateSection.swift`, `BarcodeSupport.swift`, `LabelScanService.swift` (stub), wherever `DuplicateMatcher.candidates` is called. CLAUDE.md: duplicate matching in HealthCore, never auto-save AI output, never merge values across sources, undo via `edit(undoManager:)`.

## Input Dependencies
Task 1's HealthCore API; task 2's Scan Food sheet (read-now path).

## Output Artifacts
Barcode-from-photos behaviour and the stub launch argument, for task 5's UI tests.

## Implementation Notes
<details>
- Read plan 58's "Barcodes in the photos of a skipped scan" section and Plan Clarifications.
- Task 3 runs in parallel and edits `FoodsView.swift`, `EntryForm.swift`, `NewItemCommands.swift` and deletes `CaptureSheet.swift`; don't edit those. If you must touch the Scan Food sheet's read-now path, keep the change small and mention it.
- HealthCore rules are already tested in task 1; no new Linux test unless you add a rule. UI tests are task 5.
</details>
