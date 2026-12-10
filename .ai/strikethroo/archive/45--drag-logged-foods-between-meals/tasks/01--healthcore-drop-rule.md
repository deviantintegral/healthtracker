---
id: 1
group: "drop-rule"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthCore drop rule for dragged foods

## Objective
Add the one decision a drop makes (nothing, move or copy, and which entries) as a generic HealthCore function, tested on Linux.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [ ] A `LogDropRule` (in `Packages/HealthCore/Sources/HealthCore/QuickLogging/LogClipboard.swift`, next to `LogClipboardRule`) decides a drop: given the dragged entries with their meal IDs, the target (a saved meal's ID, or an empty meal, which no entry is in) and whether a copy was asked for, it returns nothing, move(entries) or copy(entries).
- [ ] A move skips entries already in the target and is nothing if all are; a move onto an empty meal moves all; a copy applies to every entry, its own meal included; no entries gives nothing.
- [ ] `cd Packages/HealthCore && swift test --filter LogClipboard` passes, with tests covering each case above; the full `swift test` passes.

## Technical Requirements
Generic over identifiers (`<EntryID: Hashable & Sendable, MealID: Hashable & Sendable>`), like `MealSlot` and `LogClipboardRule`. No Apple-only imports.

## Input Dependencies
None.

## Output Artifacts
`LogDropRule` and its result type, used by the app's drop handler (task 4).

## Implementation Notes
<details>
Suggested shape (adjust names to fit the file's style; doc comments on every public item, matching neighbouring comments):

```swift
/// What dropping dragged foods on a meal does.
public enum LogDropAction<EntryID: Hashable & Sendable>: Hashable, Sendable {
    case nothing
    case move([EntryID])
    case copy([EntryID])
}

public enum LogDropRule {
    /// `target` is the saved meal dropped on, or `nil` for an empty meal.
    public static func action<EntryID, MealID: Hashable>(
        dragging entries: [(id: EntryID, meal: MealID?)], onto target: MealID?, copying: Bool
    ) -> LogDropAction<EntryID>
}
```
Rules: empty input → `.nothing`. copying → `.copy(all ids in order)`. Otherwise `moving = entries.filter { target == nil || $0.meal != target }`; empty → `.nothing`, else `.move(moving ids)`.

Tests go in the existing HealthCore clipboard test file (`ls Packages/HealthCore/Tests/HealthCoreTests/ | grep -i clipboard`), as one or two `@Test` functions covering: move onto own meal → nothing; move onto another saved meal → move all; move onto empty meal → move all; mixed selection (some already in the target) → move only the others; copy onto own meal and onto another → copy every entry; empty drag → nothing.

Test philosophy: write a few tests, mostly integration; test custom business logic and edge cases; don't test framework behaviour or trivial getters; combine related scenarios.
</details>
