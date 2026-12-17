---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swift
  - swift-testing
complexity_score: 6
complexity_notes: "Touches scaling used by many callers; contained in HealthCore with Linux tests."
execution_profile: "standard-implementation"
---
# HealthCore: measured ratios and the new amount rules

## Objective
Add the measured g↔ml ratio to `ServingScaler`, and rework `AmountRules` (units with every named size, default with the last unit and the liquid rule, unit switching, half step), removing presets and conversion.

## Skills Required
Swift (Foundation-only), Swift Testing.

## Acceptance Criteria
- [ ] `ServingScaler.factor` converts ml against per-100 g (and grams against per-100 ml, and the missing unit against a per-serving base) through the first size with positive grams and ml; still throws `notConvertible` without one.
- [ ] `AmountRules(basis:servings:foodName:)` exposes `units` (g, ml, then named sizes serving/package/others; plain metric names skipped when that unit is offered unless kinded), a size/kind lookup for labels, `defaultAmount(lastAmount:)`, `quantity(afterSwitching:to:)` and half-step helpers. `AmountPreset`, `presets`, `converted`, `isSameAmount` are removed.
- [ ] `AmountPrefill.initialAmount` and `SpokenFoodMatcher.amount` take an optional `foodName`.
- [ ] `cd Packages/HealthCore && swift test` passes, including new tests for each rule above and a relog/ingredient match through a ratio.

## Technical Requirements
`Nutrition/Serving.swift`, `Nutrition/AmountRules.swift`, `QuickLogging/QuickLogging.swift`, `Siri/SpokenFoodMatcher.swift`, tests in `Tests/HealthCoreTests`.

## Input Dependencies
None.

## Output Artifacts
The HealthCore API the app and HealthStore use.

## Implementation Notes
<details>
See the plan's Clarifications and "Amount rules". Default order: last amount as stored if it scales; 1 × label serving (basis serving, else kind serving); 100 ml for per-100 ml or liquid; 100 g; 100 ml; 1 × first named unit. Liquid: ml scales and a drink word in the name, no dry word, whole-word case-insensitive. Switching: named → 1; g/ml → converted current amount rounded to whole number when it scales; else keep. Half step: next/previous multiple of 0.5, min 0.5.
</details>
