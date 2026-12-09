---
id: 3
group: "scan-food-entry-points"
dependencies: [2]
status: "completed"
created: 2026-12-08
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Scan Food entry points and menus

## Objective
Make Scan Food the only scan entry point: one toolbar button in Foods, one in Add Food (including its empty state), one File > Scan Food… (⇧⌘O) command, and dropped/pasted/imported photos opening Scan Food with the photos checked for a barcode first. Remove `CaptureSheet` and anything only it used.

## Skills Required
SwiftUI app structure, commands and toolbars on iOS and macOS.

## Acceptance Criteria
- [ ] Foods' toolbar has one Scan Food button (identifier `scan-food`, a barcode/viewfinder SF Symbol) instead of Scan Barcode and Scan Label; it opens the sheet with `.inBackground` and plan 57's reveal (`onQueue` → clear a hiding search/favourites filter, scroll to the row; close the sheet).
- [ ] Add Food shows one Scan Food (identifier `entry-scan-food`) in place of Scan Barcode and Scan Label, including the empty-state button; it opens the sheet with `.now`, and the chosen/created food goes to the amount as today.
- [ ] `NewItemCommands`: File > Scan Food… (⇧⌘O) replaces New Food from Photos… and New Food from Barcode Photo… / Scan Barcode…; ⌥⌘O is no longer assigned. `NewItem` cases are reduced accordingly. It works in every window (opens in the key window's Foods), as today's commands do.
- [ ] Photos dropped or pasted on Foods, or imported from an iPhone, open Scan Food with those photos: they're checked for a barcode first (as the barcode step already does for added photos); a match reacts as at the barcode step; otherwise they fill the front and panel slots and the sheet shows the photo step.
- [ ] `CaptureSheet.swift` is deleted, with no dead code left (search for `CaptureSheet`, `ScanStart` fields, `foodFromPhotos`, `.scan(` cases).
- [ ] macOS and iPhone builds succeed with no warnings on a Mac VM; exit 75 = no VM, report it.

## Technical Requirements
`HealthTracker/Foods/FoodsView.swift`, `HealthTracker/Log/EntryForm.swift`, `HealthTracker/App/NewItemCommands.swift` and wherever `NewItem` is handled, `HealthTracker/Scanning/CaptureSheet.swift` (delete). CLAUDE.md "Mac-assed" rules (menu command, shortcut, undo, multiple windows).

## Input Dependencies
Task 2's Scan Food sheet.

## Output Artifacts
Final entry points and identifiers (`scan-food`, `entry-scan-food`, the File menu item) for task 5.

## Implementation Notes
<details>
- Read plan 58 and task 2's report (the sheet API) in the task file's notes or `git log`. Task 4 runs in parallel and edits `PendingScanRunner.swift`, `PendingScansSection.swift`, `ScanReviewSheet.swift`, `LabelScanService.swift` and possibly the Scan Food sheet's read-now path; avoid those files except where the sheet's init must change, and keep any change there minimal.
- No new HealthCore test (no new rule). UI tests are task 5.
</details>
