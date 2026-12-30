---
id: 2
group: "persistence"
dependencies: [1]
status: "in-progress"
created: 2026-12-29
skills:
  - swiftdata
  - swift-testing
complexity_score: 6
execution_profile: "demanding"
---
# Add NutrientGoal in SchemaV18 with its write helper, undo and SetupHold

## Objective
Store dated nutrient goals and write them through one helper (plan: "The model", "Writes, undo and duplicates", "CloudKit schema and deployment").

## Skills Required
swiftdata, swift-testing

## Acceptance Criteria
- [ ] `SchemaV18.swift` copies SchemaV17 and adds `NutrientGoal` with exactly the plan's six attributes, each `@Attribute(.allowsCloudEncryption)` and optional or defaulted. SchemaV17 is frozen as SchemaV16 is, and the public typealiases are in SchemaV18.swift.
- [ ] `HealthStoreMigrationPlan` lists SchemaV18 with a lightweight, documented V17 to V18 stage. `git grep SchemaV17` shows only SchemaV17.swift, the migration plan, tests of the migration and historical docs.
- [ ] `NutrientGoal.set(_:amount:from:timeZone:in:)` is the only writer besides the restorer's cleanup, undo and `SetupHold.discard`.
- [ ] `SetupHold`, `UserData.exists`, `UndoableModels.swift` and `DaySummary` cover the model.
- [ ] `CloudKitSchema.ckdb` has `CD_NutrientGoal`, produced by the repository's generator code, and `swift run --package-path Packages/HealthCore CloudKitSchemaTool check Packages/HealthStore/CloudKitSchema.ckdb` exits 0.
- [ ] HealthStore tests are written for the cases below. They can't run on Linux: `scripts/mac-vm/run.sh packages` or CI proves them.

## Technical Requirements
AGENTS.md "Schema and storage" and "Undo and confirmations". No warnings.

## Input Dependencies
Task 1's records and selector.

## Output Artifacts
`NutrientGoal`, `NutrientGoal.set`, `NutrientGoal.history`, `DaySummary.nutrientGoals: [Nutrient: NutrientGoalRecord]` and `DaySummary.nutrientProgress(_:)`.

## Implementation Notes
<details>
<summary>Details</summary>

- Model: `nutrientRaw: String = ""`, `amount: Double?`, `effectiveFrom: Date = Date.now`, `timeZoneIdentifier: String = TimeZone.current.identifier`, `createdAt: Date = Date.now`, `updatedAt: Date = Date.now`. Computed `effectiveDay` and `record`, as on `CalorieGoal`.
- `set` takes a `Nutrient`; an internal overload takes the raw string, so a restore keeps a goal for a nutrient this app doesn't know. It finds the day's records for that nutrient, updates the one `NutrientGoalSelector` prefers, sets `updatedAt` and deletes the others. Under a `SetupHold` it only updates or deletes records the hold owns; otherwise it inserts one and calls `hold.add(createdAt)`.
- Under a hold, the inserted record must win over the other device's: `updatedAt` is now, so it does.
- Look at how the commit that added SchemaV17 changed each file: `git show e43f9cbd -- Packages/HealthStore`.
- Schema file: follow `docs/development.md` ("Regenerate the CloudKit schema file"). With no Mac, run HealthCore's `CloudKitSchemaFile(model:)` on Linux from a throwaway package outside the repository, and let CI's `CloudKitSchemaFileTests` confirm the bytes.
- Tests: migration from V17 keeps data and starts with no goals; set twice in a day leaves one record; a later day adds one and the earlier day keeps its goal; clear; duplicates resolved and removed; undo and redo of set and clear; hold leaves another device's record alone and `discard` removes only this device's; `DaySummary` carries the goal of its day.

Meaningful tests only ("write a few tests, mostly integration"): custom business logic, critical workflows and data transformations, edge cases and error conditions, integration points. No tests of framework behaviour, trivial getters or static configuration. Combine related scenarios.

</details>
