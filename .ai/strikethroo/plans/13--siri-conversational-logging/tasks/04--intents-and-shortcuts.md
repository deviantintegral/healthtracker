---
id: 4
group: "healthintents"
dependencies: [1, 2, 3]
status: "completed"
created: 2026-12-04
skills:
  - app-intents
  - swiftdata
complexity_score: 7
complexity_notes: "The intents share one action layer (testable without Siri) and one confirmation contract; splitting log, change and ask intents would duplicate that layer across tasks."
---
# Siri intents, App Shortcuts and package tests

## Objective
Add the log, change, delete and question intents and the `AppShortcutsProvider`, with the decisions in a testable action layer, and package tests that prove every write path and the confirm-when-unsure rules.

## Skills Required
App Intents (parameters, disambiguation, confirmation, dialogs); SwiftData.

## Acceptance Criteria
- [x] `LogFoodIntent` logs several items into one meal in one save only when every item is `.single`; `.several` asks with `requestDisambiguation`; `.needsAmount` asks for the amount with the food's servings; any `.none` logs nothing, names the food, and offers to open New Food with that name.
- [x] `LogWeightIntent`, `ChangeFoodEntryIntent` (through `FoodEntry.setAmount` and `Meal.setTimestamp`), `ChangeWeightIntent` (through `WeightEntry.update`), `DeleteFoodEntryIntent` and `DeleteWeightIntent` (through `HealthRecords.delete`, always after `requestConfirmation`) write only through HealthStore helpers, with `edit(undoManager: nil)`. Health-origin weights are refused with a spoken reason.
- [x] `AskCaloriesLeftIntent`, `AskNutrientTotalIntent`, `AskDayLogIntent` and `AskTrendIntent` answer from `DaySummary` and `TrendLoader` through `SiriAnswers`.
- [x] Every intent sets `authenticationPolicy` to require an unlocked device: `grep -L authenticationPolicy` over the intent files prints nothing.
- [x] `AppShortcutsProvider` has phrases for log food, log weight, calories left and what I ate.
- [x] Package tests (CI macOS job, `swift test --package-path Packages/HealthIntents`) cover single, several and none, needs-amount, one save for several items, a version bump on change, a tombstone on delete, refusal of Health-origin weights, and that the answers match `DaySummary` and `TrendReport`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
AppIntents; HealthStore helpers only; no network. Undo isn't recorded for Siri writes (no window undo manager).

## Input Dependencies
Tasks 1–3.

## Output Artifacts
Intents and shortcuts the app exposes; tests run by CI.

## Implementation Notes
<details>

- Keep `perform()` thin: a `@MainActor` `SiriActions` type takes a `ModelContainer` (or context), `now`, `timeZone` and units, and returns outcome enums; intents turn outcomes into dialogs, disambiguation and confirmation. Tests drive `SiriActions` directly against an in-memory `HealthStoreContainer.make(.inMemory)`.
- Day/meal: `SpokenLogTarget.make` with today's meals as `MealSlot`s.
- Nutrient parameter: an `AppEnum` mirroring `Nutrient`.
- Trend range parameter: an `AppEnum` mirroring `TrendRange` (week, month, six months, year). Arbitrary custom ranges aren't supported by `TrendLoader`; record that in the PR.
- Tests: test philosophy — "write a few tests, mostly integration". Test critical workflows and edge cases; no tests for framework behaviour.
</details>
