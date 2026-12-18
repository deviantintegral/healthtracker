---
id: 8
group: "review"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Scan review form: values to check and iPhone photo row

## Objective
B7: when a scan's review has flags, the food form opens on "N values to check" with a row per flagged field that scrolls to it; on iPhone the photos show as a thumbnail row in the form.

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [ ] With non-empty `flags`, `FoodForm`'s first section is "\(n) values to check" ("1 value to check"), one row per field from task 1's helper, each naming the field and scrolling to it (`ScrollViewReader`, ids on flagged rows); the table-wide flag row is "Nutrition".
- [ ] On compact width with photos, a tappable thumbnail row at the top of the Nutrition section opens Quick Look through the existing `photoPreview`; regular width keeps the inspector. The toolbar photo button shows its title on iPhone.
- [ ] New Food and Edit Food (no flags, no photos) are unchanged.
- [ ] `ScanFlowTests.testStubbedScanPrefillsAFlaggedFoodThatSaves` asserts the section, its count, and that choosing a row brings its field on screen; evidence captures it light and dark on iPhone and Mac.
- [ ] `build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/FoodForm.swift` (`body`, `FlagNotes`, `ScanPhotosModifier`). Use `@Environment(\.horizontalSizeClass)` for compact width.

## Input Dependencies
Task 1 (flagged-fields helper). Plans 72 and 73 touch this file: merge `main` first and keep their changes.

## Output Artifacts
The summary section and iPhone photo row.

## Implementation Notes
<details>
- Field names for rows: reuse the labels the form already shows ("Name", "Brand", "Values Are", "Serving Weight", nutrient names).
- If plan 73's "More Nutrients" group has landed, scrolling to a collapsed nutrient must open the group first.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>
