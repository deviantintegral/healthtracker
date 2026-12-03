---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - swift
  - swift-testing
complexity_score: 5
---
# Nutrient catalogue, nutrient values and serving scaling in HealthCore

## Objective
Add the pure nutrition value types to HealthCore: the nutrient catalogue (units, label order, HealthKit identifier strings), `NutrientValues` with addition and scaling, kJ↔kcal conversion, the label basis and serving sizes, and the entry-amount scaling that reports impossible conversions. Remove the plan-1 demo `DailySummarizer`.

## Skills Required
swift (value types, Codable), swift-testing.

## Acceptance Criteria
- [x] `Nutrient` enum covers the full label set: energy, total fat, saturated fat, trans fat, polyunsaturated fat, monounsaturated fat, cholesterol, sodium, potassium, total carbohydrate, dietary fibre, total sugars, added sugars, protein, vitamin A, vitamin C, vitamin D, calcium, iron. Each has a stable `String` raw value, a canonical `NutrientUnit` (kcal, g, mg, µg), a label display order (`CaseIterable` order) and its HealthKit dietary quantity identifier as a string (e.g. `HKQuantityTypeIdentifierDietaryEnergyConsumed`).
- [x] `NutrientValues` (Codable, Equatable, Sendable) maps nutrients to amounts in canonical units, encodes keyed by raw value, treats missing as unknown, and supports `+` (unknown stays unknown only if missing from both), `scaled(by:)` and subscript access.
- [x] `EnergyUnit` (kcal, kJ) with conversion (1 kcal = 4.184 kJ).
- [x] `LabelBasis` (Codable): `.serving(name:, grams:, milliliters:)` with optional weight/volume, `.per100Grams`, `.per100Milliliters`. `ServingSize` (name, optional grams, optional millilitres).
- [x] `EntryAmount` (Codable): `.servings(count, servingName)`, `.grams(Double)`, `.milliliters(Double)`. `ServingScaler.factor(for:basis:servings:)` returns `Result<Double, ScalingError>` (or throws), with `ScalingError.notConvertible` when, for example, grams are logged against a per-serving basis with no serving weight.
- [x] `DailySummarizer`, `HealthSample`, `DailySummary` and their tests are removed.
- [x] `swift test` in `Packages/HealthCore` passes on Linux, with tests for: every basis × amount combination including impossible conversions; kJ↔kcal; `NutrientValues` addition with missing nutrients and scaling; Codable round trip with stable keys.
- [x] No Apple-only imports in HealthCore.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Files under `Packages/HealthCore/Sources/HealthCore/Nutrition/`.

## Input Dependencies
None.

## Output Artifacts
Value types used by task 02 (daily calculations), task 03 (SchemaV2 attributes) and the UI tasks.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters, framework behaviour and static configuration; combine related scenarios.

- Scaling rules: the factor multiplies the label's values.
  - basis `.serving(name, g?, ml?)`:
    - `.servings(n, name)` where name matches the basis serving → n.
    - `.servings(n, other)` → if `other` is in `servings` with grams and the basis has grams: n × other.grams / basis.grams; same with ml; else notConvertible.
    - `.grams(x)` → x / basis.grams if known, else notConvertible. `.milliliters` likewise.
  - basis `.per100Grams`: `.grams(x)` → x/100; `.servings(n, s)` → n × s.grams/100 if s has grams; ml → notConvertible.
  - basis `.per100Milliliters`: mirror image with ml.
- Encode `NutrientValues` as `[String: Double]` so unknown future keys decode by being dropped (decoding ignores unknown raw values).
- HealthKit identifier strings (no HealthKit import): energy `HKQuantityTypeIdentifierDietaryEnergyConsumed`, fat `…DietaryFatTotal`, saturated `…DietaryFatSaturated`, polyunsaturated `…DietaryFatPolyunsaturated`, monounsaturated `…DietaryFatMonounsaturated`, cholesterol `…DietaryCholesterol`, sodium `…DietarySodium`, potassium `…DietaryPotassium`, carbohydrate `…DietaryCarbohydrates`, fibre `…DietaryFiber`, sugars `…DietarySugar`, protein `…DietaryProtein`, vitamin A `…DietaryVitaminA`, vitamin C `…DietaryVitaminC`, vitamin D `…DietaryVitaminD`, calcium `…DietaryCalcium`, iron `…DietaryIron`. Trans fat and added sugars have no HealthKit type: `nil`.
- Canonical units: energy kcal; fats, carbohydrate, fibre, sugars, protein g; cholesterol, sodium, potassium, vitamin C, calcium, iron mg; vitamin A, vitamin D µg.
</details>
