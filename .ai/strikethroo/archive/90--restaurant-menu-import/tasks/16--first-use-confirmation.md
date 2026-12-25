---
id: 16
group: "restaurants-ui"
dependencies: [15]
status: "completed"
created: 2026-12-24
skills:
  - swiftui
  - swiftdata
complexity_score: 5
execution_profile: "demanding"
---
# First-use confirmation and logging a restaurant food

## Objective
Add the confirmation the user chose: the first time a restaurant food is used its nutrition is shown, then it is copied into My Foods (and logged, from Add Food) in one undoable change. A food whose menu values changed since it was copied asks again.

## Skills Required
SwiftUI flows on iOS and macOS, writing through HealthStore helpers inside one undoable edit.

## Acceptance Criteria
- [x] Choosing a Restaurant Foods row whose status is `.new` shows a confirmation in the layout a barcode match uses (the Product Found step from plan 74): the food's name in an editable field, the restaurant, the serving, every nutrient value, any check flags in words, and the menu's source and import date.
- [x] In Add Food the confirmation's action is Use This Food: it continues to the amount form, and logging there copies the food with `RestaurantFoodStore.food(for:...)` and logs it with `FoodEntry.log` inside one `modelContext.edit(undoManager:_:)`, so one Undo removes both. Add Food stays open after the log, as it does for other foods.
- [x] In Foods the same screen's action is Add to My Foods; what happens after adding (whether Edit Food opens) follows what a reference food does on `main` today.
- [x] A row whose status is `.copied` skips the confirmation: Add Food goes straight to the amount form for that food, and Foods opens that food.
- [x] A row whose status is `.changed` shows the confirmation with both sets of values where they differ and two actions: Update My Food (through `RestaurantFoodStore.update`, which uses `Food.replaceLabel`) and Add as New Food. Each is one undoable edit, wrapped with the log when in Add Food.
- [x] If a food with the same name and brand already exists without a menu link, the confirmation offers it as plan 74's Product Found does for a matching existing food (using `DuplicateMatcher`), and choosing it links nothing and uses that food.
- [x] Cancel at any step changes nothing. On iPhone the edit offers Undo in a banner where the codebase's rule requires it.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings on macOS and iPhone, and `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (exit 75: say so).
- [x] From what task 7 built (these take precedence where they differ): a copy the user has edited also reports `.changed`, so the confirmation's wording says the menu and the food in My Foods differ, never that the menu changed. When several copies exist and none matches, Update My Food updates the most recently created copy (change `RestaurantFoodStore.status` and its test accordingly), not the oldest.
- [x] From what task 15 built: the hook is each screen's `choose(_ result: RestaurantMenuSearch.Result)` in `EntryForm` and `FoodsView`; `result.status(in:)` returns nil when the menu is gone (then show nothing and refresh). In Foods, a Restaurant Foods row gets a context menu (Add to My Foods…) and, with the inspector open, a selected row shows the food's values and the same action instead of the empty state.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App code can't be built in the Linux VM. Build and test on a Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`); exit 75 means no VM was available: say so and let CI check it. Never claim unbuilt code works.
- SwiftUI plus Apple frameworks only. Mac rules: every feature has a menu command with a shortcut, works with undo and in several windows. A view whose toolbar button presents a sheet reads the presentation state in its body (`.observes(sheet == nil)`, issue #34).
- User edits go through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- The glossary says "food", never "item" or "product", in anything a person reads.
- Find the Product Found step (`grep -rln "Product Found" HealthTracker`) and reuse its view components rather than copying them; extract a shared piece only if a small one falls out naturally.
- Add Food logs only through `FoodEntry.log(_:amount:into:orNewMealOf:…)` inside one `ModelContext.edit(undoManager:_:)` per food. Read how a reference food is copied and logged in `EntryForm.swift` (around the `ReferenceFoodStore.food(for:in:)` call) and mirror it.

## Input Dependencies
Task 15 (the section and its row handler), task 7 (`RestaurantFoodStore`).

## Output Artifacts
The complete search-to-log flow for task 18.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Put the confirmation view in `HealthTracker/Foods/RestaurantFoods.swift` or a sibling file `RestaurantFoodConfirmation.swift`.
- The default amount for the amount form comes from `AmountRules` as for any food; a food with no weight logs by servings.
- An edited name is passed to `RestaurantFoodStore.food(for:in:named:context:)`.
- Titles and buttons (adjust to the glossary): title "Check Nutrition"; "Use This Food"; "Add to My Foods"; "Update My Food"; "Add as New Food".
- Accessibility identifiers on the name field and each action; list them in your report for task 18.
- Siri, the Apple Watch, Spotlight and the recipe ingredient picker are unchanged: they see the food once it is in My Foods.

</details>
