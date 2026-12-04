---
id: 2
group: "healthcore"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - swift-testing
complexity_score: 4
---
# Consistency and plausibility checks that flag suspect fields

## Objective
Produce per-field flags for a normalised label so the review form can highlight values the user should check, and combine normalisation and checks into one `LabelDraft` builder.

## Skills Required
swift, swift-testing.

## Acceptance Criteria
- [x] `LabelField` (name, brand, basis, servingWeight, nutrient(Nutrient)) and `LabelFlag` (field plus a reason with a short English explanation).
- [x] Checks: energy vs 4/4/9 from carbohydrate/protein/fat within a documented tolerance (alcohol and fibre caveat in a comment); sugars ≤ carbohydrate, added sugars ≤ sugars, fibre ≤ carbohydrate, saturated + trans ≤ fat; plausible per-100 g ranges (macronutrients ≤ 100 g, energy ≤ 900 kcal per 100 g); serving weight or volume missing on a per-serving basis; unmapped nutrient rows; fields the model reported as uncertain.
- [x] `LabelDraftBuilder.build(from: ScannedLabel) -> LabelDraft` (normalised values plus flags).
- [x] `swift test` in `Packages/HealthCore` exits 0, with tests that trigger every rule and a clean label that produces no flags.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only, in `Packages/HealthCore/Sources/HealthCore/LabelScanning/`.

## Input Dependencies
Task 1 (`ScannedLabel`, `NormalizedLabel`, `LabelNormalizer`).

## Output Artifacts
`LabelDraft`, `LabelFlag`, `LabelField`, `LabelDraftBuilder` used by the scanner (task 4) and the review form (task 6).

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Energy tolerance: flag when |stated − computed| > max(20 kcal, 20 % of stated). Labels round, and fibre and sugar alcohols skew the 4 kcal/g estimate. Skip the check unless carbohydrate, protein and fat are all known.
- Range checks need per-100 g values: apply them when the basis is per 100 g, or the serving has grams (scale by 100 / grams).
- Map uncertain field names from the model ("energy", "totalFat", "name", "servingWeight", …) to `LabelField`; ignore names that don't map.
</details>
