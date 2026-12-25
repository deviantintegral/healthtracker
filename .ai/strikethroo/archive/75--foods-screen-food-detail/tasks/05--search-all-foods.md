---
id: 5
group: "search"
dependencies: [3]
status: "completed"
created: 2026-12-16
skills:
  - swift-healthcore
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# Search all foods on the Foods tab

## Objective
Make Foods' search say it covers every food (plan 75, "Search all foods", user feedback 2026-12-16): prompt "Search All Foods", a scope row with the catalogue's rounded count before typing (iOS), and "My Foods" and "Reference Foods" sections, through the same component as plan 70's Add Food.

## Skills Required
HealthCore (Foundation-only Swift with Linux tests) and SwiftUI lists.

## Acceptance Criteria
- [ ] First check `main` for plan 70's shared search component and count function (`git fetch && git log origin/main --oneline | head`; grep `Search All Foods` in `HealthTracker/` and the count helper in HealthCore). If present, reuse them; otherwise build them as below so plan 70 can reuse them.
- [ ] HealthCore: a small function that rounds a count down for an "at least" figure (for example 12,345 → 12,000; below 1,000 to the nearest hundred; zero handled), with Swift Testing tests in `Packages/HealthCore/Tests`. `cd Packages/HealthCore && swift test` passes on Linux.
- [ ] App: a small shared component beside `ReferenceFoodsSection` in `HealthTracker/Foods/ReferenceFoods.swift` (or a new file in `HealthTracker/Foods/`): the prompt string, the scope row ("Search 12,000+ foods, including yours and Reference Foods from Health Canada, USDA and UK data"; without the number until the catalogue has loaded), and a "My Foods" section wrapper.
- [ ] Foods tab: prompt "Search All Foods" on every platform; on iOS, while `searchPresented` and the text is empty, the scope row (`foods-search-scope`) is the first list row, not selectable and with no context menu; while searching, the user's matches sit under "My Foods" (`foods-section-my-foods`) above "Reference Foods". No Results, favourites and To Review behave as before.
- [ ] `docs/ui-text.md`: add "Search All Foods" as the search prompt to the glossary (My Foods or Reference Foods row), unless plan 70 did. No "Food Database" anywhere.
- [ ] Add Food and the recipe ingredient picker are not changed here (plans 70 and 76).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
HealthCore must not import Apple-only frameworks. The count comes from `ReferenceCatalogue.foods.count` via `ReferenceSearch.catalogue()` at run time; never hard-code it. Warning-free.

## Input Dependencies
Task 3 (both edit `FoodsView.swift`; run after it). Plan 70 may have landed parts of the component.

## Output Artifacts
The search component and count function, used by Foods (and by plan 70 if it lands later); new identifiers for task 7.

## Implementation Notes
<details>
- Read `FoodsView.list` (the `List`, `.searchable`, `.overlay`) and `ReferenceFoodsSection`, `ReferenceSearch` in `ReferenceFoods.swift`.
- HealthCore tests follow the package's existing Swift Testing style (look at a nearby test file in `Packages/HealthCore/Tests/HealthCoreTests/`).
- Format the number with the user's locale (`formatted()`), then append "+" inside the localized string.
- Wrapping `ForEach(filteredFoods)` in a `Section` must keep `.onDelete` and row tags working; keep it a `Section` with a header only while searching so the unsearched list looks as now.
- The test write-up rule: write a few tests, mostly integration; test the rounding's edges (0, 999, 1,000, 12,345) and nothing trivial.
</details>
