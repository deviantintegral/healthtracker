---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
  - swift-testing
complexity_score: 2
---
# Recipe rating rule and backup field in HealthCore

## Objective
Add the 1-5 star rating rule (valid range, out-of-range values read as unrated) to HealthCore and an optional `rating` to `HealthBackup.Food`, with Linux tests.

## Skills Required
Swift and Swift Testing (Foundation only).

## Acceptance Criteria
- [ ] `RecipeRating` in HealthCore: `range` 1...5, `normalized(_ Int?) -> Int?` (nil or out of range → nil).
- [ ] `HealthBackup.Food.rating: Int?`, decoded leniently, absent when nil; `currentFormatVersion` unchanged.
- [ ] Tests: normalisation; a backup with a rating round-trips; an older file without it decodes as nil.
- [ ] `cd Packages/HealthCore && swift test` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
A new HealthCore source next to the recipe calculator, `Backup/HealthBackup.swift`, tests in `Packages/HealthCore/Tests/HealthCoreTests/`.

## Input Dependencies
None.

## Output Artifacts
`RecipeRating`, `HealthBackup.Food.rating`.

## Implementation Notes
<details>
Follow how `referenceID` was added to `HealthBackup.Food` (init parameter with default nil, `c.lenient(Int.self, .rating)` in the decoder). Test philosophy: write a few tests, mostly integration; test custom logic only (normalisation and backup compatibility), not trivial getters.
</details>
