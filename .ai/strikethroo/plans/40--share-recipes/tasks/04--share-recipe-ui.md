---
id: 4
group: "app"
dependencies: [2]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - uniform-type-identifiers
complexity_score: 5
execution_profile: "standard-implementation"
---
# Share a recipe from the app

## Objective
Declare the `.htrecipe` type and add Share entry points: Share… in the Foods context menu, a Share button in the recipe editor's toolbar for a saved unchanged recipe, and File > Share Recipe… on the Mac; disabled with the reason when the recipe needs fixing.

## Skills Required
swiftui, uniform-type-identifiers

## Acceptance Criteria
- [ ] Info.plist exports `ca.furrypaws.healthtracker.recipe` (`.htrecipe`, conforming to `public.zip-archive` and `public.data`) and a document type for it.
- [ ] A `Transferable` with a `FileRepresentation` named after the recipe (unsafe characters replaced).
- [ ] Share entry points as above; plain foods get none. Under `-ui-test-backups`, Share writes the file to the UI-test folder instead of opening the share sheet.
- [ ] Builds warning-free on macOS and iOS (Mac VM or CI).

## Technical Requirements
`ShareLink`, `Transferable`, `UTType(exportedAs:)`, Commands with focused values.

## Input Dependencies
Task 2.

## Output Artifacts
App files under `HealthTracker/Foods` and `HealthTracker/Sharing`.

## Implementation Notes
<details>
Check new shortcuts with `grep -rn keyboardShortcut HealthTracker`.
</details>
