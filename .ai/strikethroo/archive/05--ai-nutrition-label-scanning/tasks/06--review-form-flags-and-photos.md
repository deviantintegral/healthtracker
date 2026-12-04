---
id: 6
group: "app"
dependencies: [5]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
complexity_score: 5
---
# Review form with flagged fields, photos and the unavailable fallback

## Objective
Open plan 3's Food form pre-filled from a scan, with flagged fields marked and explained, the scan photos viewable for comparison, and a short reason (with a Settings link where possible) when the model was unavailable. Saving creates a Food exactly as manual entry does; Cancel discards everything.

## Skills Required
swiftui.

## Acceptance Criteria
- [x] `FoodForm` accepts optional flags and photos. Flagged fields show system warning styling (an `exclamationmark.triangle.fill` in `.orange`/`.yellow`) and the flag's explanation; each flagged row has accessibility identifier `flag-<field>`.
- [x] A "Photos" button in the form shows the front and panel photos (sheet on iOS, inspector on macOS).
- [x] When the scan was unavailable or failed, the form opens with whatever the draft has (blank otherwise), the photos, and a banner with the reason; on iOS the banner links to Settings via `UIApplication.openSettingsURLString`.
- [x] `ScanReviewSheet` runs `LabelScanService` with a progress view, then shows the form; Save inserts the Food through `modelContext.edit(undoManager:)`, so undo works.
- [x] The front image stays in memory on the review until task 12 stores it as a thumbnail.
- [x] CI builds and the existing UI tests still pass.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI only, plus `UIApplication.openSettingsURLString` on iOS. Files under `HealthTracker/Scanning/` and `HealthTracker/Foods/FoodForm.swift`.

## Input Dependencies
Task 5 (`LabelScanService`, `ScanReview`).

## Output Artifacts
`ScanReviewSheet(front:panel:)` used by the iOS and Mac capture flows (tasks 7, 8).

## Implementation Notes
<details>
- Keep `FoodForm`'s existing initialiser working for manual entry (defaults for the new parameters).
- No unit tests: view code; the UI test in task 9 covers the stubbed flow and flagged field.
</details>
