---
id: 4
group: "skipped-photo-barcodes"
dependencies: [1, 2]
status: "completed"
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
- [x] Background (Foods): `PendingScanRunner`, when reading a scan with no barcode and no `food` (not a correction), checks the front and panel photos with `BarcodeReader.gtin(in:)`, chooses with task 1's front-wins function, and stores the result on the `PendingScan` (`barcode` digits) when it stores the reading. The undo/dismiss re-fetch rule in `run` is kept.
- [x] Read now (Add Food): the read-now review checks the photos the same way (alongside plan 56's early work, not after it) and puts the barcode on the draft unless the sheet already has a scanned one.
- [x] Both reviews (`PendingDraftReview` and the read-now `ScanReviewSheet`) pass the draft's barcode to `DuplicateMatcher` (task 1), so a food with that barcode is listed first in Possible Duplicate (say why, e.g. "Same barcode"). If the user saves a new food while another food has that barcode, the new food is saved without it (barcode stays on the existing food). Use Existing / Update Existing are unchanged.
- [x] A barcode only in the bundled data is just kept; nothing bundled is shown or merged. Never look a barcode up over the network.
- [x] Stub: the stubbed scanner reports a sample barcode for photos only when a UI test asks (e.g. `-stub-photo-barcode <digits>`), in stub code only; default behaviour unchanged.
- [x] No schema, backup or HealthStore model change.
- [x] macOS and iPhone builds succeed with no warnings on a Mac VM, and `swift test --package-path Packages/HealthStore` passes there if HealthStore changed; exit 75 = no VM, report it.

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

## Execution Notes

- HealthStore: `Food.matchDescription` passes `barcode`. New `BarcodeFoodStore.keep(_:on:in:)` gives a food a barcode only when it has none and no other food (`existingFood`, so recipes count too) has it. `PendingScan.finish(with:photoBarcode:)` (defaulted) keeps a photo barcode only on a scan with no barcode that isn't a correction. `PendingScan.resolve(with:in:)` is now `@MainActor` and goes through `keep`, so a new food saved while another food has the barcode is saved without it.
- App: `FoodDraft.matchDescription` passes `barcode`; `DuplicateReasons.explanation` says "Same barcode; …" for a barcode match. `BarcodeReader.gtin(in: ScanPhotos)` reads both photos and picks with `ScanBarcodes.choose`. `PendingScanRunner` and the read-now `ScanReviewSheet` run it in a task alongside the label read (only when there's no scanned barcode; the runner also skips corrections). `ScanReviewSheet` saves through `keep`, and Use Existing / Update Existing give the chosen food the barcode when it has none, as a queued scan's `resolve` does. `ScanFoodSheet` is unchanged.
- Stub: `-stub-photo-barcode <digits>` (`LabelScanService.stubPhotoBarcodeArgument`) makes the stubbed `BarcodeReader.gtin(in:)` return that GTIN for every photo (including photos added at the barcode step). Without it the stub finds none, as before.
- Tests: `DuplicateFoodTests.aFoodWithTheDraftsBarcodeComesFirstAndARecipeNever`, `BarcodeFoodStoreTests.aPhotoBarcodeIsKeptOnlyOnADraftWithoutOne`, `aNewFoodIsSavedWithoutABarcodeAnotherFoodHas`, `keepGivesABarcodeOnlyToAFoodWithoutOneWhenNoOtherFoodHasIt`.
- Verified on utm-mac-1: HealthStore `swift test` 162 tests passed; `scripts/mac-vm/run.sh build` exit 0, macOS and iPhone with no warnings.
- Not done: the food form's Barcode row is read-only, so the plan's "can be cleared on the food form" isn't possible yet.
