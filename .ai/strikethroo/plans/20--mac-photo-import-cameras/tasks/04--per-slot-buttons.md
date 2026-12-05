---
id: 4
group: "capture-sheet"
dependencies: [1, 2, 3]
status: "completed"
created: 2026-12-04
skills:
  - swiftui-macos
complexity_score: 5
---
# Per-slot buttons in the Mac Scan Label sheet

## Objective
Give the Front and Nutrition Panel slots their own Choose File…, Choose from Photos… and Take Photo… buttons (a Replace menu and Remove when filled), wired through the slot rules, the single file importer and the camera sheet.

## Skills Required
SwiftUI on macOS.

## Acceptance Criteria
- [ ] Each slot shows its buttons with identifiers `capture-<front|panel>-choose-file`, `-choose-photos`, `-take-photo`, `-replace`, `-remove`, and VoiceOver labels naming the slot.
- [ ] Photos from a slot's button always go into that slot; drop, paste, Import from iPhone and Swap still work.
- [ ] An unreadable file or Photos item shows "This file isn't a photo HealthTracker can read" in the slot.
- [ ] Take Photo… is hidden when no camera is connected and stub mode is off; the camera is presented once, outside the form, with the photo added in `onDismiss` (#57 rule).
- [ ] File > New Food from Photos… opens the panel for the Front slot once the sheet has appeared.
- [ ] The intro text names the per-slot buttons and drop, paste and Import from iPhone or iPad.
- [ ] iOS flow unchanged; macOS and iOS build on the Mac VM.

## Technical Requirements
SwiftUI `PhotosPicker`, `.fileImporter`, `.sheet(onDismiss:)`.

## Input Dependencies
Tasks 1, 2 and 3.

## Output Artifacts
An updated `CaptureSheet.swift`.

## Implementation Notes
<details>
Keep the slot section a reusable view so plan 19 can reuse it.
</details>
