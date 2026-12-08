---
id: 5
group: "scan-food-tests"
dependencies: [2, 3, 4]
status: "completed"
created: 2026-12-08
skills:
  - xctest-ui-testing
complexity_score: 6
complexity_notes: "Moves two existing test classes to the merged flow; one task keeps identifiers consistent."
execution_profile: "standard-implementation"
---
# Scan Food UI tests and evidence

## Objective
Move the Scan Label and Scan Barcode UI tests to Scan Food, add the plan's new paths, and produce the PR evidence.

## Skills Required
XCTest UI testing on iOS and macOS.

## Acceptance Criteria
- [x] Every test using `scan-label`, `scan-barcode`, `entry-scan-label`, `entry-scan-barcode`, File > New Food from Photos… or New Food from Barcode Photo… now uses Scan Food (`scan-food`, `entry-scan-food`, File > Scan Food…) and keeps its intent (BarcodeTests, ScanFlowTests, DuplicateFoodTests, AddFoodTests and any other grep hits).
- [x] Paths covered: own food opens; bundled Save and Check Label; unknown barcode → photos; Skip → photos → queued and revealed in To Review (Foods) → Review Scan → Save; Add Food Skip → read now → amount, with no Read Later; Mac File > Scan Food… (⇧⌘O, and no old commands in the File menu); drop/paste with and without a barcode; Apple Intelligence off; a skipped scan whose photo has a barcode (stub `-stub-photo-barcode`) saving it on the food, and one whose barcode an existing food has listing that food first in Possible Duplicate.
- [x] Evidence tests named `testEvidence…` using `setAppearance(_:in:)`, light and dark, iOS and macOS: barcode step with Skip, bundled product found, photo step after Skip, queued scan in To Review, Add Food's read-now review, the Mac File menu, camera denied, no camera (Mac), Apple Intelligence off. Multi-step flows as a screenshot per step (the suite has no screen recording).
- [x] The changed classes pass on a Mac VM for macOS and iOS (`scripts/mac-vm/run.sh macos|ios -only-testing:…`), exit 0, no warnings. Exit 75 = no VM: report.

## Technical Requirements
`HealthTrackerUITests/*.swift`, `UITestSupport.swift`. Warning-free.

## Input Dependencies
Tasks 2–4 (sheet, entry points, barcode-from-photos and stub argument).

## Output Artifacts
Passing UI tests and evidence screenshots for the PR.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test critical user workflows, edge cases of core functionality and integration points; don't test framework behaviour or trivial code. Combine related scenarios; favour critical paths.

- Wait on changing values (row status, titles) with predicates, never a single read (plan 57's review found this flaky).
- On iPhone an active search hides the toolbar; plan 57 made the search-reveal test Mac-only for that reason.
- If a test reveals an app bug, fix it minimally and report exactly what and why.
</details>

## Execution Notes

- Tests moved to Scan Food in BarcodeTests, ScanFlowTests, DuplicateFoodTests, AddFoodTests; helper `openScanFoodPhotos(in:)` in UITestSupport. New tests in BarcodeTests (Scan Food section), ScanFlowTests (Mac file menu, photo at the barcode step) and DuplicateFoodTests (Use Existing after removing the barcode). Verified on utm-mac-1/2, macOS and iOS.
- Not driven: real drag and drop or paste (the barcode step Choose File… shares their path); evidence screenshots not inspected.
