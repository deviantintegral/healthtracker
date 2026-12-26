---
id: 7
group: "tests"
dependencies: [3, 4, 5, 6]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# FoodDetailTests: gate and evidence tests

## Objective
Add `FoodDetailTests` covering the detail, Log…, the toolbar menus, the empty state and search, plus B18 in `ReferenceFoodsTests`, and the evidence screenshots and video the PR needs (plan 75, "Tests").

## Skills Required
XCUITest on iPhone, iPad and macOS.

## Acceptance Criteria
- [ ] New `HealthTrackerUITests/FoodDetailTests.swift`, added to the `foods` and `recipes` lists in `.github/scripts/ui-test-selection.sh`; `.github/scripts/ui-test-selection.sh --check` reports nothing missing.
- [ ] Gate tests (few, combined): (a) iPhone: tap a seeded recipe with a method → `food-detail-method` shows; Edit opens the recipe editor; Cancel and Back return to the list. (b) Tap a food → Log… → set an amount → `entry-save` → the Log (or Today) shows the entry; on the Mac, ⌘Z removes it. Mac: Food > Log… enabled with one food selected, disabled with two. (c) The "+" menu lists its four items; the filter menu shows Favourites and back; the empty state's two buttons open Scan Food and New Food. (d) Search: placeholder "Search All Foods"; iOS shows `foods-search-scope` when search is active and empty; a term matching a seed food and a reference food shows `foods-section-my-foods` above Reference Foods.
- [ ] `ReferenceFoodsTests`: Add to My Foods from the reference sheet closes it, shows no Edit Food, and the copy's row is selected.
- [ ] One `testEvidenceFoodDetail…` test: one launch per seed, `setAppearance(_:in:)` for dark mode; iPhone recipe detail with photo and method, plain food detail, open "+" menu, filter menu, empty state, search with both sections, and a recipe row at an accessibility size (its own launch with `-UIPreferredContentSizeCategoryName`).
- [ ] A screen recording of tap → detail → Log… → Save → entry in Today on iPhone is captured (simulator `xcrun simctl io booted recordVideo` on the Mac VM, or from the test), for the PR.
- [ ] `scripts/mac-vm/run.sh ios --changed`, `macos --changed` and `ios --evidence` pass or exit 75 (then mark the PR ready and use CI artifacts).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Seeds: `-seed-recipes YES` (check `UITestSeed.swift` for a recipe with a method and photo; add a method to a seeded recipe only if none has one). Each test under 5 minutes.

## Input Dependencies
Tasks 3, 4, 5 (behaviour and identifiers), task 6 (helpers).

## Output Artifacts
Gate and evidence tests, screenshots and a video for the PR.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test critical user workflows and integration points; don't test framework behaviour, trivial getters or static configuration; combine related scenarios; don't add one test per operation.

- Follow `FoodsWeightInspectorTests` for structure and `attachScreenshot(named:app:)`.
- Gate test names must not start with `testEvidence`.
- Put the map entries in the order the file's comments require.
- After the code is final, add the `ui-evidence` label to the PR and re-run for iPad screenshots, then remove it.
</details>
