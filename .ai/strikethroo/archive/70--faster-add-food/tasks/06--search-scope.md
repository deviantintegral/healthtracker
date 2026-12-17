---
id: 6
group: "add-food"
dependencies: [1, 5]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
complexity_score: 4
execution_profile: "standard-implementation"
---
# Make Add Food's search scope clear: Search All Foods, My Foods and Reference Foods

## Objective
From the user's feedback that the search looks like it filters only the short list: a "Search All Foods" prompt, a footer on the unsearched list saying what a search covers (with the catalogue's rounded size), and "My Foods" then "Reference Foods" sections, in one shared component plan 75 can reuse. Plan 70, "Search scope".

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] A shared component in `HealthTracker/Foods/` (e.g. `FoodSearchScope.swift`) provides the prompt string, the scope footer view and a "My Foods" section wrapper.
- [ ] Add Food's `.searchable` prompt is "Search All Foods".
- [ ] The unsearched list's "All Foods" section is titled "My Foods" (identifiers unchanged) and has the footer "Search to find any of your foods and <count> Reference Foods from Health Canada, USDA and UK data." (`entry-search-scope`), with the count from task 1's rule; until the catalogue's size is known the number is left out.
- [ ] The catalogue's size is read off the main thread (`ReferenceSearch.catalogue()`) when the sheet opens.
- [ ] In a search, own matches sit in a "My Foods" section above the existing "Reference Foods" section (source tag per row unchanged).
- [ ] If plan 75 already added an equivalent component, it is reused instead; if plan 67 already added a header for own matches, only one header remains.
- [ ] `scripts/mac-vm/run.sh build` reports no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Glossary terms only: "My Foods", "Reference Foods" (never "database"). Task 8 adds "Search All Foods" to `docs/ui-text.md`.
- Don't decode the catalogue on the main thread.

## Input Dependencies
Task 1 (count rule), task 5 (both edit `EntryForm`'s list; avoid conflicting edits).

## Output Artifacts
The shared search-scope component and Add Food's labelled sections, tested by task 7.

## Implementation Notes
<details>
`ReferenceFoodsSection` (`HealthTracker/Foods/ReferenceFoods.swift`) already has the "Reference Foods" header and source footer; `ReferenceFoodRow` already shows `ReferenceSourceTag`. `ReferenceCatalogue.foods.count` is the size. Store the count in `@State` set from a `.task` on the list. Keep the footer on whichever section is last in the unsearched list (the "My Foods" section).
</details>
