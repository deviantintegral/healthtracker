---
id: 1
group: "barcode-rules"
dependencies: []
status: "completed"
created: 2026-12-08
skills:
  - swift
  - unit-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# HealthCore barcode rules for skipped scans

## Objective
Add the two pure rules plan 58 needs to HealthCore, with Linux tests: barcode matching in `DuplicateMatcher` (a food with the same barcode is a candidate, listed first) and choosing one barcode from a skipped scan's photos (the front's wins).

## Skills Required
Swift (Foundation only) and swift-testing on Linux.

## Acceptance Criteria
- [ ] `DuplicateMatcher` can take the draft's barcode (GTIN digits, optional) and each food's barcode, and a food whose barcode equals the draft's is a candidate whatever its name or nutrition, ordered before every other candidate. Recipes stay excluded as they are today. Existing behaviour is unchanged when either barcode is nil.
- [ ] The candidate tells the UI it matched by barcode (for example a reason case), so the review can say so.
- [ ] A function (in `HealthCore/Barcodes`, e.g. on `GTIN` or a small `ScanBarcodes` type) picks the barcode to keep from the front photo's and the panel photo's barcodes: the front's when both exist, else whichever exists, else nil.
- [ ] Linux tests cover: barcode match outranks a name match; nil barcodes change nothing; a recipe with the barcode isn't a candidate; front wins; panel only; neither.
- [ ] `cd Packages/HealthCore && swift test` passes with no warnings.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Duplicates/DuplicateMatcher.swift`, `FoodMatchDescription` (wherever it's defined), `Packages/HealthCore/Sources/HealthCore/Barcodes/`, tests in `Packages/HealthCore/Tests/HealthCoreTests/`. HealthCore must not import Apple-only frameworks.

## Input Dependencies
None.

## Output Artifacts
The barcode-aware `DuplicateMatcher` API and the barcode choice function, used by task 4.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom logic, critical paths and edge cases; not framework behaviour, trivial getters or obvious code. Combine related scenarios.

- Read `DuplicateMatcher.swift` and `DuplicateMatcherTests.swift` first and follow their style. Adding an optional `barcode: String?` to `FoodMatchDescription` (defaulted to nil) is the least invasive route; check every call site compiles (grep the whole repo, including `HealthTracker/` and `Packages/HealthStore`, for `FoodMatchDescription(`) and update them only if the default doesn't cover them. App code can't build on Linux: list any app call sites you changed so the orchestrator builds them on a Mac VM.
- Barcodes are stored as GTIN-14 digit strings (`GTIN.digits`); compare those.
- Follow PRE_TASK_EXECUTION's RED → GREEN for these rules.
</details>
