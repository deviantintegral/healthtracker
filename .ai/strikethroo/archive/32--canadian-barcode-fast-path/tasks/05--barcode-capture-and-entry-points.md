---
id: 5
group: "app"
dependencies: [2, 3]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - visionkit
complexity_score: 6
---
# Barcode capture and entry points

## Objective
Add Scan Barcode next to Scan Label (Foods toolbar and the Log's Add Food) using VisionKit's live data scanner on iOS and Vision barcode reading of photos on the Mac. A hit creates or reuses the Food through BarcodeFoodStore and asks for the panel photo; a miss asks for both photos; both queue a PendingScan.

## Skills Required
swiftui, visionkit

## Acceptance Criteria
- [ ] iOS: a live scanner, a camera-denied state and an Apple Intelligence-off notice, with a stub for UI tests.
- [ ] Mac: barcodes read from photos (open panel, drop, paste, Continuity Camera) with a File menu command and a shortcut that doesn't clash.
- [ ] A hit from Add Food goes straight to the amount, like Use Existing.
- [ ] Builds on the Mac VM for macOS and iOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthTracker/Scanning, Foods and Log.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
The barcode capture sheet and its entry points.

## Implementation Notes
<details>

Complexity 6: two platforms' capture APIs. Keep CaptureSheet changes small (plan 20 edits it). A toolbar button that presents a sheet needs `.observes`.

Test philosophy (copied from task generation): write a few tests, mostly integration. Test custom business logic, critical workflows, data transformations, edge cases in core functionality and integration points. Don't test framework behaviour, trivial getters/setters, static configuration or simple CRUD.
</details>
