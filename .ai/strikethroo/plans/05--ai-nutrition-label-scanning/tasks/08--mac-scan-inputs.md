---
id: 8
group: "app"
dependencies: [1, 6]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - appkit-representables
complexity_score: 6
complexity_notes: "Four Mac input methods share one assignment step; they are one deliverable (Mac scanning) and split poorly."
---
# Mac scan inputs: open panel, drop, paste and Continuity Camera

## Objective
On macOS, start a scan from File > New Food from Photos… (open panel), dropped images on the Foods window, pasted images (⌘V) in the Foods window, and File > Import from iPhone (Continuity Camera "Take Photo"), all through the same pipeline, with a front/panel assignment step the user can swap.

## Skills Required
swiftui, appkit-representables.

## Acceptance Criteria
- [x] File > New Food from Photos… (⇧⌘O) opens an image-only open panel (`fileImporter`, one or two images).
- [x] Foods accepts dropped images (`dropDestination(for: Data.self)` or file URLs) and pasted images (`onPasteCommand`/`pasteDestination`).
- [x] File > Import from iPhone > Take Photo uses Continuity Camera through SwiftUI's `ImportFromDevicesCommands` and `importsItemProviders` (no AppKit representable was needed; deviation from the original note).
- [x] With two images, an assignment step guesses the panel with `NutritionPanelDetector` on OCR text and offers Swap; a single image is placed by the same guess, and Swap moves it.
- [x] Every input ends in `ScanReviewSheet`. Menu commands have keyboard shortcuts where standard, work in the focused window, and saved Foods undo like any insert.
- [x] CI builds and tests pass on macOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI commands, `fileImporter`, drop and paste modifiers; AppKit only through representables (Continuity Camera services). OCR through LabelScanning's `DocumentReader`.

## Input Dependencies
Task 6 (`ScanReviewSheet`); task 1 (`NutritionPanelDetector`).

## Output Artifacts
Mac entry points exercised by the UI test (task 9).

## Implementation Notes
<details>
- Requests from the menu go through the existing `NewItem`/`FocusedValues` pattern so the focused window handles them.
- The sandbox already allows user-selected read-only files.
- No unit tests: UI glue; covered by task 9 (menu path with sample photos in stub mode).
</details>
