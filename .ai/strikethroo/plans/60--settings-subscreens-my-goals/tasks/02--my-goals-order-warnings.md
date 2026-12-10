---
id: 2
group: "my-goals"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
complexity_score: 5
execution_profile: "standard-implementation"
---
# My Goals: data-flow order, Daily Calorie Goal header, no repeated warnings

## Objective
Lay out My Goals as Profile → Weight Goal input → result → Daily Calorie Goal → Goal History, rename the calorie header, point the hints the right way, and hide warnings that would repeat for the same value.

## Skills Required
SwiftUI forms. This task recomposes existing Settings section views.

## Acceptance Criteria
- [x] `MyGoalsSettingsView` renders, in order: `ProfileSettingsSection`, the Weight Goal input section, the result section (only when a goal weight is saved), the Daily Calorie Goal section (field `goal-value`, warnings, footer), and Goal History.
- [x] `WeightGoalSettingsSection` is split so its input section and its result-plus-footnote section can be placed separately, sharing one `WeightGoalStatus` binding owned by `MyGoalsSettingsView`. Its status reload (`changeToken` task) runs once, not twice.
- [x] `GoalSettingsSection` splits its Goal History into a separately placeable section, or keeps it directly after the calorie section (either way the order above holds).
- [x] The calorie section header reads "Daily Calorie Goal". The field label stays "Daily Goal".
- [x] Hints: the missing-profile text says Profile **above** ("Add your birth date and height in Profile above, or keep logging meals and weight to learn your maintenance."). The no-calorie-goal text says **below** ("Set a Daily Goal below to see when you would reach this goal, or add a target date to get a recommended daily goal.").
- [x] Warnings: the result section shows a recommendation's warnings only when today's saved calorie goal ≠ `recommendedKilocalories` (the same comparison as Use This Goal's `.disabled`). It never shows a projection's warnings. The Daily Goal field's warnings are unchanged.
- [x] Saving is unchanged: focus loss, Return, and `onDisappear` (which now also fires on Back or a tab switch). Writes go only through `CalorieGoal.set`, `WeightGoal.set`/`clear` and `UserProfile.update` inside `modelContext.edit(undoManager:)`.
- [x] Verification: `scripts/mac-vm/run.sh build` passes with no warnings (exit 75 = rely on CI).

## Technical Requirements
No HealthCore or HealthStore changes. Warnings still come from `CalorieGoalWarning`; only which rows are shown changes.

## Input Dependencies
Task 1: `MyGoalsSettingsView` exists and is hosted as the My Goals pane on both platforms.

## Output Artifacts
The final My Goals pane, with identifiers unchanged (`goal-value`, `weightGoal.goalField`, `weightGoal.result`, `weightGoal.warning`, `dailyGoal.warning`, `weightGoal.useThisGoal`, `profile.*`, `goal-history-row`). Add `dailyGoal.header` on the header text for tests.

## Implementation Notes
<details>
<summary>Details</summary>

- Files: `HealthTracker/Settings/WeightGoalSettingsSection.swift`, `GoalSettingsSection.swift`, `ProfileSettingsSection.swift`, `MyGoalsSettingsView.swift` (from task 1).
- A simple split: give `WeightGoalSettingsSection` a `part` parameter (`.input`, `.result`), or extract `WeightGoalResultSection` into its own struct taking the status, units and calorie goals. The status-loading `.task(id: changeToken)` and its `@Query`s should live in one place: move them into `MyGoalsSettingsView` (or keep them in the input section only). Don't run two loaders.
- `useThisGoal` disables when `todaysCalorieGoal == kilocalories`. Use the same `todaysCalorieGoal` to decide: `if todaysCalorieGoal != recommendation.recommendedKilocalories { warnings(recommendation.warnings) }`. In the `.projection` case, drop `warnings(projection.warnings)`.
- Header: in `GoalSettingsSection`, change `Text("Calorie Goal")` to `Text("Daily Calorie Goal").accessibilityIdentifier("dailyGoal.header")`.
- `missingText` is in `WeightGoalSettingsSection`. Update its two strings as in the acceptance criteria, following `docs/ui-text.md` (sentence case, full stop).
- Keep the rule from CLAUDE.md: "a Section's modifiers apply to its header and footer too". Keep `.onSubmit`/`.onChange(of: focused)` on rows, not Sections.
</details>
