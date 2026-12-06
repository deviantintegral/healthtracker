---
id: 5
group: "app"
dependencies: [2, 4]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - networking
complexity_score: 6
complexity_notes: "Sheet, loader and entry points are one user flow; split from the editor review (task 6)."
---
# Import Recipe sheet, page loader and entry points

## Objective
Add the Import Recipe sheet (link with Paste, photos via camera, Photos, files, Mac drop/paste), the ephemeral https page loader, the import service that runs the pipeline and matcher, and the File > Import Recipe… (⌥⇧⌘N) and Foods toolbar entry points.

## Skills Required
SwiftUI, URLSession.

## Acceptance Criteria
- [ ] Loader in `HealthTracker/RecipeImport/` uses an ephemeral session, https only, timeout and size cap, plain-language errors; stub mode returns a bundled sample page.
- [ ] Sheet reuses plan 20's photo import pieces and camera; shows progress with Cancel and error states with next steps.
- [ ] `-stub-label-scanner` stubs the reader and loader.
- [ ] Menu command and toolbar item present the sheet; shortcut doesn't clash (`grep -rn keyboardShortcut HealthTracker`).
- [ ] Builds on the Mac VM for macOS and iOS.

## Technical Requirements
SwiftUI, PhotosUI, URLSession.

## Input Dependencies
Tasks 2 and 4.

## Output Artifacts
`RecipeImportSheet`, `RecipePageLoader`, `RecipeImportService`, the import result the editor takes.

## Implementation Notes
<details>
Follow the plan's "Page Download" and "Import Sheet and Entry Points" sections. No new unit test here beyond the UI tests in task 7 (UI glue; the logic is tested in HealthCore).
</details>
