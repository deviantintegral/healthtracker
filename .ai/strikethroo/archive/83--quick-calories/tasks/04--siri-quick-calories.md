---
id: 4
group: "siri"
dependencies: [1, 3]
status: "completed"
created: 2026-12-16
skills:
  - app-intents
  - swift-testing
complexity_score: 6
complexity_notes: "Two intents and a new resolution path with an each/total question; kept together because both share SiriActions' quick path and its tests."
execution_profile: "demanding"
---
# Log quick calories by Siri and Shortcuts

## Objective
"Log 2 slices of pizza at 260 calories each" logs Pizza, 2 slices, 520 kcal, with no Food; plus a typed `LogQuickCaloriesIntent` for Shortcuts (plan: "Siri and Shortcuts").

## Skills Required
App Intents; Swift Testing against an in-memory store.

## Acceptance Criteria
- [x] `SiriActions.resolve` tries `SpokenQuickCalories.parse` first: `.quickCalories(QuickCalories)` when clear, `.quickCaloriesBasisUnclear(SpokenQuickCalories.Parsed)` when Siri must ask; other items fall through to `SpokenFoodMatcher` unchanged. `SiriActions.quickCalories(_ parsed:, basis:)` turns the answer into a value.
- [x] `LogFoodIntent`: new optional parameter for the basis (an `AppEnum` "Each" / "In Total", in `AppEnums.swift`), asked with `SiriAnswers.quickCaloriesBasisQuestion`; quick items are collected with food items into one `actions.log` call (one meal, one save). Its description notes stated calories are logged as given.
- [x] The logged answer names quick items with `SiriAnswers.quickItem` and keeps the calories-left sentence.
- [x] `SiriActions.logQuickCalories(_ value: QuickCalories, meal:day:)` logs through `Meal.spokenTarget` and the HealthStore helper inside `edit(undoManager: nil)`.
- [x] New `LogQuickCaloriesIntent` (title "Log Quick Calories"; parameters Energy `Measurement<UnitEnergy>` per serving, Name `String?`, Servings `Double?` (default 1), Meal, Day; `authenticationPolicy = .requiresAuthentication`; `supportedModes = .background`). `.calories` and `.kilocalories` both read as kcal; kJ converted. Invalid values throw a spoken error, logging nothing.
- [x] `HealthTracker/Siri/HealthShortcuts.swift` adds an `AppShortcut` with "Log quick calories in \(.applicationName)", short title "Quick Calories", image "flame".
- [x] No `context.insert`/`context.delete` in HealthIntents (`grep -rn "context\.\(insert\|delete\)" Packages/HealthIntents/Sources` prints nothing).
- [x] HealthIntents tests cover: the pizza example (one entry, 520 kcal, no Food created: Food count unchanged); a mixed item list (a food and a quick item in one meal); unclear basis resolution then each vs total; `logQuickCalories` with kcal, `.calories` and kJ; an invalid value logs nothing.
- [x] `scripts/mac-vm/run.sh packages` passes (exit 75: leave to CI).

## Technical Requirements
`Packages/HealthIntents/Sources/HealthIntents/{SiriActions,LogIntents,AppEnums}.swift`, `HealthTracker/Siri/HealthShortcuts.swift`. Keep intents thin; decisions in `SiriActions`.

## Input Dependencies
Task 1 (parser, answers), task 3 (`FoodEntry.logQuickCalories`, `SpokenLogItem` quick items).

## Output Artifacts
Siri and Shortcuts support; README/CLAUDE.md text in task 8.

## Implementation Notes
<details>
- Unit conversion helper belongs in `SiriActions` (testable), not the intent.
- Siri behaviour on a device (how "260 calories" arrives as a Measurement) is unverified in CI; note it for the PR.
- Meaningful tests only ("write a few tests, mostly integration"): test custom business logic, critical workflows and data transformations, edge cases and error conditions, and integration points. Do not test framework behaviour, trivial getters or static configuration. Combine related scenarios.
</details>
