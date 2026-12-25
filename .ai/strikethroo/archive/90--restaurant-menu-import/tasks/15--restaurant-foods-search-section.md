---
id: 15
group: "restaurants-ui"
dependencies: [7]
status: "completed"
created: 2026-12-24
skills:
  - swiftui
  - swift-concurrency
complexity_score: 4
execution_profile: "standard-implementation"
---
# Restaurant Foods in search

## Objective
Show saved menus' foods in food search: a Restaurant Foods section between My Foods and Reference Foods, in Add Food and on the Foods screen.

## Skills Required
SwiftUI lists and search on iOS and macOS, with search work kept off the main thread.

## Acceptance Criteria
- [x] `HealthTracker/Foods/RestaurantFoods.swift` holds a `RestaurantFoodsSection` (header "Restaurant Foods") and the search that feeds it: it loads saved menus' names, identifiers and items once, refreshes when a menu changes, and runs `RestaurantMenuSearch.search` in a detached task with the same debounce the reference search uses, so typing never blocks the main thread.
- [x] Add Food (`HealthTracker/Log/EntryForm.swift`) and Foods (`HealthTracker/Foods/FoodsView.swift`) show the section between My Foods and Reference Foods when the query has matches, and not at all when it has none or no menu is saved.
- [x] A row shows the food's name and a detail line with the restaurant and the energy in the user's unit (and the serving when there is one), in the style of the other rows' detail lines; VoiceOver reads it as one sentence.
- [x] Whether a menu food that is already copied into My Foods still shows under Restaurant Foods follows what Reference Foods do for a copied reference food; read that behaviour in `ReferenceFoods.swift` and match it.
- [x] Choosing a row calls a handler the screen provides; in this task the handler opens the first-use flow's placeholder: in Add Food it goes to the amount form for the copy when `RestaurantFoodStore.status` is `.copied`, and otherwise does nothing yet (task 16 adds the confirmation). The build has no unused-code warnings.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings on macOS and iPhone (exit 75: say so).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App code can't be built in the Linux VM. Build and test on a Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`); exit 75 means no VM was available: say so and let CI check it. Never claim unbuilt code works.
- SwiftUI plus Apple frameworks only. Mac rules: every feature has a menu command with a shortcut, works with undo and in several windows. A view whose toolbar button presents a sheet reads the presentation state in its body (`.observes(sheet == nil)`, issue #34).
- User edits go through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- The glossary says "food", never "item" or "product", in anything a person reads.
- Read `HealthTracker/Foods/ReferenceFoods.swift` (the section, its debounce and `Task.detached` search near the top) and how `EntryForm.swift` and `FoodsView.swift` place `MyFoodsSection` and `ReferenceFoodsSection`; add the new section the same way.
- The recipe ingredient picker (`RecipeEditor.swift`) is out of scope and must not show restaurant foods.

## Input Dependencies
Task 7 (`RestaurantFoodStore`), task 5 (`RestaurantMenuSearch`), task 6 (`RestaurantMenuStore.menus`).

## Output Artifacts
`RestaurantFoodsSection` and its row handler, for task 16.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Decode each menu's items once per change, not per keystroke: key the cache on the menus' identifiers and `modifiedAt`.
- Search limit: 25 rows, like a section that sits between two others should; say "More results: keep typing" only if the reference section already does something similar, otherwise just cap.
- Keep the edits in `EntryForm.swift` and `FoodsView.swift` minimal; task 16 edits them next.
- If plan 75's Foods changes are on `main` when you start (labelled My Foods and Reference Foods sections on the Foods screen), follow that layout.

</details>
