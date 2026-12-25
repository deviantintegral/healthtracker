---
id: 17
group: "restaurants-ui"
dependencies: [7, 14, 16]
status: "completed"
created: 2026-12-24
skills:
  - swiftui
  - swiftdata
complexity_score: 5
execution_profile: "standard-implementation"
---
# Restaurants list and a restaurant's menu

## Objective
Add the Restaurants list in Foods: browse a saved menu by the file's own headings, see where it came from, and rename it, import a newer menu or delete it.

## Skills Required
SwiftUI navigation, lists, menus and commands on iOS and macOS, with undoable writes through HealthStore.

## Acceptance Criteria
- [x] Foods shows a Restaurants row at the top of its list when at least one menu is saved (with the number of restaurants), presented the way Foods presents its other screens on `main`. It opens `RestaurantsView`: saved restaurants by name, each with its number of foods and import date (locale-formatted).
- [x] On the Mac a menu command with a free keyboard shortcut opens the Restaurants list in the frontmost window and is disabled when none is saved; `grep -rn keyboardShortcut HealthTracker` confirms the shortcut isn't taken, and the command is in the menu where the codebase puts similar "show" commands.
- [x] Choosing a restaurant shows its menu: foods grouped under the file's headings in menu order (foods with no heading first), searchable within the restaurant, each row with serving and energy. Above or below the list: the source (the file's name, or an Open Link row for a link) and "Imported" with the date.
- [x] Choosing a food there opens the same first-use confirmation as search does, with Add to My Foods (or opens the copy when it is already in My Foods).
- [x] The restaurant's actions: Rename… (a field, refusing an empty name), Import Newer Menu… (opens `RestaurantImportSheet` fixed to this restaurant) and Delete Restaurant…, which asks "Delete Juniper Lane Grill and its 142 foods? Foods you’ve added to My Foods stay." with a Delete Restaurant button. On the Mac these are also in the row's context menu.
- [x] Rename and delete go through `RestaurantMenuStore` inside `modelContext.edit(undoManager:_:)` with action names; on iPhone and iPad a delete offers Undo in a banner (`UndoOffer.after`, `.undoBanner`); on the Mac Edit > Undo restores the restaurant with every food.
- [x] With no restaurants saved the list is unreachable from the row, but the view still has an empty state for the moment the last one is deleted: what Restaurants are for and an Import Restaurant Menu… button.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings on macOS and iPhone (exit 75: say so).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App code can't be built in the Linux VM. Build and test on a Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`); exit 75 means no VM was available: say so and let CI check it. Never claim unbuilt code works.
- SwiftUI plus Apple frameworks only. Mac rules: every feature has a menu command with a shortcut, works with undo and in several windows. A view whose toolbar button presents a sheet reads the presentation state in its body (`.observes(sheet == nil)`, issue #34).
- User edits go through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- The glossary says "food", never "item" or "product", in anything a person reads.
- Read how `FoodsView.swift` presents the To Review section and other destinations, and how `PendingScansSection` adds a section at the top of the list; add the Restaurants row the same way.
- Every delete on iOS offers Undo in a banner; read `HealthTracker/Shared/UndoBanner.swift` and an existing caller.
- Dates and counts come from formatters; plurals through localised strings.

## Input Dependencies
Task 7 (`RestaurantFoodStore`), task 14 (the import sheet's presentation in Foods), task 6 (`RestaurantMenuStore`), task 16 (the confirmation view).

## Output Artifacts
`RestaurantsView` and the restaurant menu screen, for task 18.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Files: `HealthTracker/Foods/RestaurantsView.swift` (list and one restaurant's menu).
- A 375-food menu must scroll smoothly: decode the items once when the screen opens, and use lazy rows.
- Shortcut suggestion: ⌥⌘R, if free. Record the choice in your report so task 20 documents it.
- Accessibility identifiers for the Restaurants row, each restaurant row, the actions menu and its three actions, and the delete confirmation's button; list them in your report.
- If plan 75's food detail navigation is on `main`, present the Restaurants list and a restaurant's menu the way it presents a food's detail.

</details>
