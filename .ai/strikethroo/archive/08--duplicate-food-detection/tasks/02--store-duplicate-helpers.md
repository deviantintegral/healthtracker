---
id: 2
group: "persistence"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swiftdata
  - swift-testing
complexity_score: 5
---
# HealthStore helpers: candidates, Update Existing and Merge

## Objective
Add the HealthStore data operations behind the feature: find duplicate candidates for a draft, replace an existing Food's label data and thumbnail from a reviewed scan, and merge Foods into one kept Food. Cover them, including undo of a merge, with HealthStore tests on macOS CI.

## Skills Required
swiftdata, swift-testing.

## Acceptance Criteria
- [ ] `Food.duplicateCandidates(for:in:)` fetches all Foods, maps them to `FoodMatchDescription`, and returns the matched Foods with their `DuplicateCandidate` (score, reasons), best first, at most 3.
- [ ] `Food.replaceLabel(basis:servingSizes:nutrients:thumbnailData:)` replaces the label basis, serving sizes, nutrients and thumbnail and bumps `modifiedAt`; name, brand and notes are kept; FoodEntries are untouched.
- [ ] `Food.merge(_:into:in:)` repoints every FoodEntry of each merged Food to the kept Food, fills the kept Food's empty thumbnail, brand and notes from the merged Foods most-logged first, deletes the merged Foods, and changes nothing else on the kept Food. It is one function so a caller can wrap it in one `modelContext.edit(undoManager:)`.
- [ ] HealthStore tests cover candidates, Update Existing (label data and thumbnail replaced, name/brand/notes kept, entry snapshots unchanged), merge (entries repointed, merged Foods deleted, only empty fields filled, daily totals unchanged) and undo of a merge (Foods and links restored). They pass on macOS CI (`swift test --package-path Packages/HealthStore`).
- [ ] No model or schema change: `git diff origin/main -- Packages/HealthStore/Sources/HealthStore/Schema*.swift` is empty.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftData, `ModelContext.edit(undoManager:)` from `ModelUndo.swift`, Swift Testing. HealthStore must not import UI frameworks.

## Input Dependencies
Task 1's `DuplicateMatcher` API.

## Output Artifacts
`Packages/HealthStore/Sources/HealthStore/DuplicateFoods.swift` and `Packages/HealthStore/Tests/HealthStoreTests/DuplicateFoodTests.swift`.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Extend `SchemaV4.Food` (like `Queries.swift`) so the helpers follow the model into later schema versions via typealiases.
- Merge: never touch FoodEntry snapshots or Health sync versions; only `entry.food` changes. Ignore the kept Food if it's also in the merged list.
- Undo test: follow `ModelUndoTests` (in-memory container, `groupsByEvent = false`, read the store through a fresh context).
- Daily totals: compare `Meal.nutrients` (or `DailyCalculations`) before and after the merge.
- This Linux VM can't build HealthStore; only CI verifies it.
</details>
