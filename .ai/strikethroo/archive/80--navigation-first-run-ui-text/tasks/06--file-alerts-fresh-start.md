---
id: 6
group: "backup-ui"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Choose Another File… in the file alerts, and Fresh Start's button in the form

## Objective
Offer Choose Another File… and Cancel in the backup and recipe file alerts when another file can help, and move Fresh Start's Erase All Data into the form on iOS (plan 80, "File Alerts With a Next Step" and "Fresh Start's Erase Button"; findings D15, D21, C22).

## Skills Required
SwiftUI alerts and forms; XCUITest.

## Acceptance Criteria
- [ ] `HealthTracker/Backup/BackupFlow.swift`: `BackupMessage` has a flag (for example `offersAnotherFile: Bool = false`), set for "Couldn’t Open the File", "Backup Is Damaged" and "Not a HealthTracker Backup". With it, the alert shows `Button("Choose Another File…")` (`backup-message-choose-file`), which opens the backup file importer exactly as Restore from Backup… does, and `Button("Cancel", role: .cancel)`; otherwise OK as now.
- [ ] `RecipeImportFailure` (`HealthTracker/Sharing/RecipeImportReviewSheet.swift`) has the same flag, set when the file couldn't be read or the error is `.notARecipe`, `.damaged` or `.tooLarge`. `FoodsView`'s "Can’t Import Recipe" alert then shows Choose Another File… (`import-recipe-file-choose-file`), which sets `recipeFileImporterShown = true` after the alert closes, and Cancel.
- [ ] The recipe review's own import-error alert, recipe save errors, photo preview and export messages are unchanged.
- [ ] `HealthTracker/Backup/FreshStartSheet.swift`: on iOS the confirm phase has no `.destructiveAction` item; the form ends with a section containing a full-width `Button("Erase All Data", role: .destructive)` with identifier `fresh-start-confirm`, running the same `runFreshStart()`. Cancel stays in `.cancellationAction`. macOS keeps its toolbar button.
- [ ] `BackupUITests`: the not-a-backup test asserts `backup-message-choose-file` exists and closes the alert with Cancel; `dismissMessage` presses OK or Cancel, whichever exists; the Fresh Start helpers scroll to `fresh-start-confirm` if needed. `RecipeSharingTests`: one refusal (not a recipe or damaged) asserts `import-recipe-file-choose-file` and closes with Cancel; its `dismissMessage` handles both. Tests don't drive the system file picker.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `.alert(_:isPresented:presenting:actions:message:)`, `.fileImporter`, `Form`/`Section`, `#if os(iOS)`.

## Input Dependencies
None.

## Output Artifacts
Updated alerts and Fresh Start sheet with their UI tests.

## Implementation Notes
<details>
- Opening the importer from inside the alert's action can race the alert's dismissal; set a pending flag and open the importer from `.onChange` of the message becoming nil, or dispatch to the next run loop, as the code already does for other chained presentations.
- In `BackupFlow`, the importer is driven by `importKind`; Choose Another File… sets `importKind = .backup` (check how Restore from Backup… does it).
- On iOS, `.frame(maxWidth: .infinity)` on the button's label makes it full width in a `Form` row.
- Tests: "write a few tests, mostly integration"; assert the buttons and the close path, not the file picker.
- App code can't be built on Linux; use the Mac VM (`ios --changed`, `macos --changed`).
</details>
