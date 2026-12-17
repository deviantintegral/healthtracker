---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthCore: goal progress fields, trend wording and maintenance rounding

## Objective
Compute and word everything the Weight header and the progress lines need, once, in HealthCore: the start weight, trend weight, progress fraction and change since start on `WeightGoalSummary`; the progress line with the trend weight; the change line; maintenance rounded to 10 kcal; and the watch snapshot's optional trend weight.

## Skills Required
Swift (HealthCore, Foundation only) and Swift Testing on Linux.

## Acceptance Criteria
- [ ] `WeightGoalSummary` carries `startKilograms`, `trendKilograms` (optional), `progressFraction` (optional, 0…1) and `changeKilograms` (optional, trend − start), filled by `WeightGoalSummary.make`; existing initialiser calls still compile (new parameters defaulted).
- [ ] Fraction: share of start→goal distance covered by the trend, clamped to 0…1; exactly 1 when reached or when start equals goal; 0 when moving away; `nil` without a trend. Direction comes from the start weight.
- [ ] `WeightGoalText.progress` (both overloads) takes the trend weight and an option to include it (default on): compact "Trend 79.6 kg · 4.6 kg to go · by Mar 12", spoken "Trend weight 79.6 kilograms, 4.6 kilograms to go, by March 12", reached "Goal Reached · Trend 75.2 kg" / "Goal reached, trend weight 75.2 kilograms". With no trend or the option off, output is unchanged from today.
- [ ] A change line in `WeightGoalText`: "Down 2.4 kg from 82.0 kg", "Up 0.8 kg from 82.0 kg", "No change from 82.0 kg" (when it rounds to 0.0), with spoken forms in words; pounds supported.
- [ ] A public helper rounds kilocalories to the nearest 10 (the planner's private `roundedToTen` made shared and used by the planner too).
- [ ] `WatchSnapshot` gains optional `trendKilograms`, set from `WeightGoalSummary.trendKilograms`; no `currentFormatVersion` bump; an older snapshot JSON without it still decodes.
- [ ] `cd Packages/HealthCore && swift test` passes, including new tests for: summary fields (loss, gain, passed goal, moving away, no trend, start equals goal), progress line with/without trend in every state and both styles, change line (kg, lb, zero), rounding, snapshot round-trip and old-snapshot decode.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `Packages/HealthCore/Sources/HealthCore/Goals/WeightGoalPlanner.swift` (summary), `Goals/WeightGoalText.swift`, `Watch/WatchSnapshot.swift`, and tests in `Packages/HealthCore/Tests/HealthCoreTests/` (`WeightGoalPlannerTests`, `WeightGoalTextTests`, the watch snapshot tests).
- HealthCore must not import Apple-only frameworks. No warnings.

## Input Dependencies
None.

## Output Artifacts
New `WeightGoalSummary` fields, `WeightGoalText` progress-with-trend and change line, the rounding helper, `WatchSnapshot.trendKilograms` — used by tasks 3 and 5.

## Implementation Notes
<details>
<summary>Guidance</summary>

- `WeightGoalSummary.make(goal:plan:)` receives the plan; the planner's input trend is not on the plan today. Add a `trendKilograms:` parameter to `make` and pass it from `WeightGoalStatus.load` (HealthStore, `Packages/HealthStore/Sources/HealthStore/WeightGoalStatus.swift`), which already has `trend`. That one-line HealthStore call-site change belongs to this task. Also update `WatchLogging.swift` only if it constructs summaries itself (it reads `WeightGoalStatus.load(...).summary`, so likely nothing to change).
- Fraction for a loss goal: `(start - trend) / (start - goal)`; for a gain goal: `(trend - start) / (goal - start)`; clamp 0…1; `isReached` → 1.
- Format numbers with `WatchWeightPicker.displayValue`/`rounded` and one decimal, as `WeightGoalText.progress` does now, and `WeightGoalText.goal` for the start weight, so displayed values agree.
- Keep text whole-sentence and consistent with `docs/ui-text.md` (Canadian English, "·" only in compact style, no symbols in spoken style).
- The change line's "No change" case: when the rounded display amount is 0.0.
- `WatchSnapshot` is Codable with optional fields for compatibility; follow how `goalDateIsTarget` was added.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, calculations and edge cases; don't test framework behaviour, trivial getters or static configuration; combine related scenarios into parameterised tests.
</details>
