---
id: 1
group: "warning-fixes"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - xcodegen
complexity_score: 2
---
# Fix the existing build warnings

## Objective
Reach zero compiler warnings in the app, its tests and the packages, and remove Xcode's "Update to recommended settings" project warning.

## Skills Required
Swift 6 diagnostics; XcodeGen `project.yml` options.

## Acceptance Criteria
- [ ] `FoodForm.swift`, `MealForm.swift` and `WeightForm.swift` import SwiftData.
- [ ] `RecipeStoreTests.swift` has no needless `try` (lines 472 and 488).
- [ ] `MigrationTests.swift:358` uses the configuration URL without `#require`.
- [ ] `project.yml` sets `options.xcodeVersion` so the generated project's `LastUpgradeCheck` matches Xcode 27.2.
- [ ] A clean `build-for-testing` on the Mac VM for macOS and `generic/platform=iOS Simulator` reports `warningCount` 0 (`xcrun xcresulttool get build-results`).
- [ ] `swift build --build-tests -Xswiftc -warnings-as-errors` succeeds for HealthStore on the Mac VM.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Warnings from CI run 47462481652 (PR #67) and 47459275492 (main).

## Input Dependencies
None.

## Output Artifacts
A warning-free tree for task 2's gate.

## Implementation Notes
<details>
Edit only the listed lines. Never edit the generated `.xcodeproj`. If Xcode still recommends settings after `xcodeVersion`, add them to `project.yml` and list behaviour-changing ones in the PR.
</details>
