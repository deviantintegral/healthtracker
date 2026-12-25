---
id: 13
group: "import-ui"
dependencies: [4, 5, 6]
status: "completed"
created: 2026-12-24
skills:
  - swiftui
  - swiftdata
complexity_score: 5
execution_profile: "standard-implementation"
---
# Import preview and saving the menu

## Objective
Build the preview the user checks before a menu is saved: the restaurant's name, what each column was read as (changeable), the foods found with flagged ones marked, and the actions Save Restaurant, Add to Menu and Replace Menu.

## Skills Required
SwiftUI forms and lists on iOS and macOS, writing through HealthStore's `RestaurantMenuStore`.

## Acceptance Criteria
- [x] `RestaurantImportPreview` in `HealthTracker/RestaurantImport/` takes a binding to a `MenuDraft`, the import's source, an optional fixed restaurant and a completion callback. It shows: a Restaurant section with the name field (pre-filled with `suggestedName`, required); a summary line with the number of foods found and how many need checking; a Columns section; and the foods grouped under their headings.
- [x] Columns: one row per column of each table, showing the header as printed and a picker with Not Used, Serving Size and every `Nutrient` by its display name. Changing it calls `setRole(..., source: .user)` and the foods update at once. A column whose role is a model guess shows a "Guess" mark that doesn't rely on colour and is read by VoiceOver. When the model was unavailable and headers went unread, a footer says so and names them.
- [x] Foods: flagged foods are listed first in a "To Check" section with the reason in words (from the label checks' existing text where it applies), then every food under its heading with its serving and energy formatted by the user's energy unit. Long names wrap; a 300-food menu scrolls smoothly (lazy rows).
- [x] When the name matches no saved restaurant the action is Save Restaurant. When it matches one (`RestaurantMenuStore.menu(named:in:)`), a footer says the restaurant is already saved and the actions are Add to Menu and Replace Menu; Replace Menu asks first, naming what is lost ("Replace Juniper Lane Grill’s menu? Its 142 foods are replaced with the 150 in this import. Foods in My Foods stay."), with the button repeating the action.
- [x] Each action writes through `RestaurantMenuStore` inside one `modelContext.edit(undoManager:_:)` with an undo action name, then calls the completion callback with the saved menu. The action is disabled, with the reason shown, while the name is empty or no foods were found.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings on macOS and iPhone (exit 75: say so). The view has SwiftUI previews (or the codebase's equivalent) for: all columns recognised; a guessed column; a flagged food; a name that matches a saved restaurant.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- App code can't be built in the Linux VM. Build and test on a Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`); exit 75 means no VM was available: say so and let CI check it. Never claim unbuilt code works.
- SwiftUI plus Apple frameworks only. Mac rules: every feature has a menu command with a shortcut, works with undo and in several windows. A view whose toolbar button presents a sheet reads the presentation state in its body (`.observes(sheet == nil)`, issue #34).
- User edits go through `ModelContext.edit(undoManager:_:)`; never set `ModelContext.undoManager`.
- The glossary says "food", never "item" or "product", in anything a person reads.
- Read `HealthTracker/RecipeImport/RecipeImportReview.swift` and `HealthTracker/Scanning/ScanReviewSheet.swift` for how review screens here lay out sections, flags and footers, and reuse their components for flag rows where they fit.
- Numbers and units come from formatters and the user's settings (`energyUnit.format(kilocalories:)`), never typed into prose. Plurals go through localised strings with interpolation, not joined fragments.

## Input Dependencies
Task 4 (`MenuDraft` and flags), task 5 (merge rules), task 6 (`RestaurantMenuStore`).

## Output Artifacts
`RestaurantImportPreview` for task 12.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- File: `HealthTracker/RestaurantImport/RestaurantImportPreview.swift`.
- The picker's nutrient list is `Nutrient.allCases` in order. Setting a column to a nutrient another column already has is allowed; the later column wins for foods that have both, and that is the draft's business, not the view's.
- Undo action names: "Save Restaurant", "Add to Menu", "Replace Menu".
- With a fixed restaurant (opened from Import Newer Menu…), hide the name field, show the restaurant's name as plain text and offer Add to Menu and Replace Menu.
- Give the name field, each column picker, the three action buttons and the To Check section accessibility identifiers, and list them in your report for task 18.
- Don't present this view anywhere yet; task 12 embeds it.

</details>
