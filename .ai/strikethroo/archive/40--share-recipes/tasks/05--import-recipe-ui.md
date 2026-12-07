---
id: 5
group: "app"
dependencies: [3, 4]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - uniform-type-identifiers
complexity_score: 6
complexity_notes: "Review sheet plus routing; both are one user flow."
execution_profile: "standard-implementation"
---
# Import a recipe file and the import review sheet

## Objective
Open `.htrecipe` files (from outside through plan 36's handler, routed by content; File > Import Recipe File… ⌘O; a Foods toolbar menu item) into an import review sheet, then Import with one undo and select the new recipe.

## Skills Required
swiftui, uniform-type-identifiers

## Acceptance Criteria
- [ ] `OpenedFile` routes by content (`recipe.json` or `backup.json`); a recipe goes to Foods' review; iOS Inbox copies are released after Import or Cancel.
- [ ] Review sheet: name, servings, nutrition per serving, photo; Recipes and Foods sections with "Uses your food", Use My Food / Add as New (default Add as New), or "New food"; Cancel and Import.
- [ ] Errors use an alert with the codec's message; a backup in Import, and a recipe in Restore, name the right command.
- [ ] Under `-ui-test-backups`, Import Recipe File… reads the newest `.htrecipe` from the UI-test folder.
- [ ] Builds warning-free on macOS and iOS.

## Technical Requirements
`fileImporter`, `onOpenURL`, `OpenedFiles`, `RecipeShareImporter`.

## Input Dependencies
Tasks 3 and 4.

## Output Artifacts
App sharing and import views and commands.

## Implementation Notes
<details>
⌘O is free (checked against every `keyboardShortcut` in `HealthTracker`).
</details>
