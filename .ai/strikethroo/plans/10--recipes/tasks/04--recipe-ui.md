---
id: 4
group: "ui"
dependencies: [3]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
  - macos-commands
complexity_score: 6
complexity_notes: "One screen plus its entry points; splitting the editor from its entry points would leave neither testable alone."
---
# Recipe editor, Foods integration and File > New Recipe

## Objective
Let the user build, edit and delete recipes from the Foods section on iPhone, iPad and Mac: recipe rows marked in the Foods list, a recipe editor sheet with an ingredient picker, File > New Recipe (⇧⌘N) and a Foods toolbar item, with every write through `RecipeStore` and undoable.

## Skills Required
SwiftUI forms, lists, sheets and navigation; Mac menu commands.

## Acceptance Criteria
- [x] Foods rows show a recipe marker ("Recipe · 4 servings · 350 kcal per serving"); opening a recipe shows the recipe editor, never the Food form.
- [x] The editor: name, servings, optional cooked weight, ordered ingredients (add via a searchable candidate picker then the amount picker; edit amount; reorder; remove by swipe, context menu or Delete key on Mac), "(deleted)" ingredients, a live per-serving summary flagging incomplete nutrients and problems, Save disabled until valid, and a real empty state.
- [x] The Food form's save calls `RecipeStore.foodDidChange`; Foods deletion uses `RecipeStore.delete`; all through `modelContext.edit(undoManager:)`.
- [x] File > New Recipe ⇧⌘N and a Foods toolbar New Recipe button; the toolbar view observes its sheet state (`.observes(sheet == nil)`).
- [x] New controls have VoiceOver labels and accessibility identifiers for UI tests.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI only (no UIKit/AppKit). Verified only on CI.

## Input Dependencies
Task 3's `RecipeStore`.

## Output Artifacts
Screens and identifiers for task 5's UI tests.

## Implementation Notes
<details>

- Reuse `AmountForm` from `EntryForm.swift` for ingredient amounts.
- `NewItem.recipe` routes to Foods.
- No new test under the test philosophy: UI is covered by task 5's UI test.
</details>
