---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthCore rules: welcome steps, progress, finish title, weight action, gentler target date

## Objective
Add every decision plan 78 needs to HealthCore, tested on Linux: the welcome's new Profile step and step count, the Skip/Done title, the log-or-correct choice for the welcome's current weight, and the gentler target date on a weight goal recommendation.

## Skills Required
Swift (Foundation-only HealthCore) and Swift Testing.

## Acceptance Criteria
- [ ] `WelcomeStep` has `profile` between `units` and `weightGoal`; `OnboardingRules.steps` returns `[intro, appleHealth?, units, profile, weightGoal]`.
- [ ] `OnboardingRules.progress(of:in:)` returns `(number, total)` for setup pages (1-based, intro excluded) and `nil` for the intro or a step not in the list.
- [ ] `OnboardingRules.finishTitle(...)` returns Skip or Done per the plan's refinement row (Done when a weight goal or today's daily goal exists, or the profile or latest weigh-in changed since the snapshot).
- [ ] `OnboardingRules.currentWeightAction(typed:prefilled:loggedThisVisit:)` returns none / log / correct as the plan defines.
- [ ] `WeightGoalPlan.Recommendation` carries an optional gentler target (day and rounded kcal), set only when the recommendation has warnings, the earliest day after the target up to `GoalConstants.projectionCapYears` whose rounded recommendation has no warnings; `nil` when none exists.
- [ ] `cd Packages/HealthCore && swift test` passes, including new tests for: steps with and without Health, progress numbers, finish title cases, every weight action, gentler date for the floor, the pace limit, both, the male floor, gaining weight, and maintenance under the floor (nil).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `Packages/HealthCore/Sources/HealthCore/Onboarding/Onboarding.swift`, `Goals/WeightGoalPlanner.swift`, and their tests under `Packages/HealthCore/Tests/`.
- No Apple-only imports. Keep `CalorieGoalWarning.warnings` as the single source for "has a warning".

## Input Dependencies
None.

## Output Artifacts
Public HealthCore API used by tasks 3 and 4: `WelcomeStep.profile`, `OnboardingRules.progress`, `finishTitle`, `currentWeightAction` (and its result enum), `Recommendation.gentlerTarget`.

## Implementation Notes
<details>
- Gentler target: after computing a recommendation with non-empty warnings, loop `day` from `target.adding(days: 1)` up to `today.adding(days: projectionCapYears * 365)`; for each compute `change = needed * kilocaloriesPerKilogram / days(today→day)`, `rec = roundedToTen(maintenance + change)`, and stop at the first `CalorieGoalWarning.warnings(forGoal: rec, ...)` that is empty. A linear scan (≤ 730 iterations) is fine and avoids rounding mistakes.
- `finishTitle` should take plain booleans (e.g. `hasWeightGoal`, `hasDailyGoal`, `profileChanged`, `weightChanged`) and return an enum (`.skip`, `.done`); the app owns the words.
- `currentWeightAction`: compare displayed values (the app passes values already rounded to the field's one decimal in the user's unit). Empty or ≤ 0 → none; equal to prefill → none; `loggedThisVisit` → correct; else log.
- Update the existing `OnboardingRules` tests that assert the step list.
- Test philosophy (copy for test work): write a few tests, mostly integration; test custom logic, edge cases and calculations; don't test framework behaviour, trivial getters or obvious code; combine related scenarios.
</details>
