---
id: 4
group: "app"
dependencies: [1, 3]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
  - macos-commands
complexity_score: 6
complexity_notes: "Several screens, but each reuses an existing flow (Foods list, Add Food picker, ingredient picker, settings)."
---
# Reference foods in Foods, Add Food and recipes; detail, Source row, Food Data Sources and Mac commands

## Objective
Show reference foods while searching Foods, Add Food and the ingredient picker; add the read-only detail with Add to My Foods, the Source row on copied Foods, the Food Data Sources screen (Settings on iOS; Settings and Help on the Mac), About credits and Food > Add to My Foods (⌥⌘K).

## Skills Required
SwiftUI on iOS and macOS; Mac menu commands.

## Acceptance Criteria
- [ ] Searching shows a Reference Foods section after the user's Foods, with source tags (VoiceOver labels), energy per 100 g in the user's unit, and no duplicates of copies.
- [ ] Logging, adding as an ingredient, starring and Add to My Foods each copy through `ReferenceFoodStore` in one undoable edit.
- [ ] Food Data Sources lists CNF, USDA and CoFID from the JSON header; reachable from Settings and Help > Food Data Sources (no shortcut).
- [ ] Food > Add to My Foods (⌥⌘K) acts on the focused window's selected reference row, is disabled otherwise, and undoes as "Add to My Foods".
- [ ] CI builds the app on iOS and macOS.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI only; HealthSync untouched. Toolbar sheets keep `.observes(...)`.

## Input Dependencies
Tasks 1 and 3.

## Output Artifacts
The UI driven by task 5's UI tests.

## Implementation Notes
<details>

- Region comes from `Locale.current.region`. Load the catalogue off the main thread on first search.
- UI text uses Canadian spelling; identifiers US spelling.
</details>
