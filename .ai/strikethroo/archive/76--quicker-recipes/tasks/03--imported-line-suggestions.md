---
id: 3
group: "recipe-import"
dependencies: [1, 2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Imported lines: one-tap suggestions, Remove All, no-amount lines to Method

## Objective
Make resolving an imported recipe's unmatched lines quick (finding B15) while unmatched lines still block Save.

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [x] `RecipeImportService.makeImport` stores each unmatched line's `IngredientMatcher.suggestion` (the user's `Food` or a `ReferenceFood`, plus amount if it fits) on `UnmatchedIngredient`.
- [x] Lines with no amount leave the rows; the editor appends them to the end of Method as one localised line; the notice gains one sentence (singular and plural forms) and the unmatched count covers only the remaining lines. "No method was found" still keys on the import's own method.
- [x] Each unmatched row shows "Use <food>" (with the amount when known; id `recipe-unmatched-use-<text>`), Choose Food… and Remove. With an amount, Use resolves the line in one tap (`review.resolve`); without, it opens the resolve amount route. A user-food suggestion shows only while that food is live.
- [x] The section header has Remove All (id `recipe-unmatched-remove-all`), confirming "Remove N lines that need a food?" with "Remove Lines". Footer text updated.
- [x] Save stays disabled while any line is unmatched.
- [x] RecipeImportTests gate test (iOS and macOS): the to-taste line is in Method and not in Needs a Food; a suggestion's one tap adds the ingredient; Remove All with confirmation clears the rest; Save then enabled. Evidence test screenshots the suggestions, the confirmation and Method, light and dark in one launch, and the unmatched section at an accessibility text size.
- [x] `run.sh build` warning-free; `run.sh ios --changed` / `macos --changed` pass (or exit 75: then CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/RecipeImport/RecipeImportService.swift`, `RecipeImportReview.swift`, `HealthTracker/Foods/RecipeEditor.swift` (wiring), `HealthTrackerUITests/RecipeImportTests.swift`. Stub data in `RecipeImportSamples.swift` ("Salt and pepper, to taste" is already a sample line).

## Input Dependencies
Task 1 (`suggestion`, no-amount rule), task 2 (editor order and navigation).

## Output Artifacts
Quicker import review in the editor.

## Implementation Notes
<details>

- In `makeImport`, the detached task already has `own + references` per line: compute `IngredientMatcher.suggestion(for: parsed, candidates: own + references)` there and return it with the match. Map `CandidateID` to `Food` (`byID`) or `ReferenceFood` (`catalogue?.food(id:)`) on the main actor, as matched rows do.
- `RecipeImport` gains `unmeasuredLines: [String]`; skip those lines from `rows` (check `IngredientMatcher.hasNoAmount(parsed)` before matching). The editor `init` appends e.g. `String(localized: "Also: \(list)")` to the method (new paragraph when the method isn't empty). Join with a `ListFormatter` or "; " — keep it a whole localised sentence (ui-text rule 14).
- `UnmatchedIngredient.suggestion`: an enum `.food(Food, EntryAmount?)` / `.reference(ReferenceFood, EntryAmount?)`.
- `UnmatchedIngredientsSection` gains `use: (UUID) -> Void` and `removeAll: () -> Void`; the editor implements `use` by building a `RecipeIngredientDraft(food:amount:)` / `(reference:amount:)` and calling `review.resolve`, or `path.append(.resolveAmount(id, food))` / `.resolveReferenceAmount` when the amount is `nil`. Live check: `food.modelContext != nil && !food.isDeleted`.
- Remove All: `.confirmationDialog` with a destructive "Remove Lines" button; add `RecipeImportReview.removeAll()`.
- Button title: "Use \(name)" or "Use \(name), \(amount.displayText)" via localised interpolation.

Test philosophy (copy for test work): write a few tests, mostly integration. Test critical user workflows and edge cases; don't test framework behaviour or obvious code. Combine related scenarios in one test.
</details>
