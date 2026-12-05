---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - swift-testing
complexity_score: 3
---
# PreferenceSyncRule in HealthCore

## Objective
Add a pure, Foundation-only `PreferenceSyncRule` to HealthCore that decides, for one preference key, what to write where (local, iCloud or nothing) on startup, a local change or an iCloud change, with Linux tests.

## Skills Required
Swift and Swift Testing.

## Acceptance Criteria
- [ ] Startup: a valid iCloud value → set local (unless equal). Otherwise a valid local value → set iCloud. Neither → nothing.
- [ ] Local change → set iCloud (unless equal). A local removal → nothing.
- [ ] iCloud change → set local, unless equal, and ignored when the iCloud value isn't one of the key's valid raw values.
- [ ] Equal values on any event → nothing (no echo loop).
- [ ] `cd Packages/HealthCore && swift test` passes, including the new `PreferenceSyncRuleTests`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Settings/PreferenceSyncRule.swift`, `Packages/HealthCore/Tests/HealthCoreTests/PreferenceSyncRuleTests.swift`. Foundation only. The rule takes the set of valid raw values, so HealthCore doesn't know `BodyWeightUnit`.

## Input Dependencies
None.

## Output Artifacts
`PreferenceSyncRule` with `Event` and `Action` types, used by the app's `PreferenceMirror` (task 2).

## Implementation Notes
<details>
Shape: `public enum PreferenceSyncRule { public enum Event { case startup, localChange, cloudChange }; public enum Action: Equatable { case none, setLocal(String), setCloud(String) }; public static func action(for:local:cloud:validValues:) -> Action }`.
An invalid local value isn't uploaded either (only valid raw values move). An invalid cloud value at startup falls through to the local rule.

Test philosophy: write a few tests, mostly integration. Test custom business logic, edge cases and error conditions in core functionality; don't test framework behaviour or trivial getters. Combine related scenarios with parameterised tests.
</details>
