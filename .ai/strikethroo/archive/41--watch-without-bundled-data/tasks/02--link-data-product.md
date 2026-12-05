---
id: 2
group: "app"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swift
  - xcodegen
complexity_score: 3
execution_profile: "standard-implementation"
---
# Link HealthCoreReferenceData from HealthStore and the app

## Objective
The iOS and macOS app and HealthStore get the data product; the watch keeps plain HealthCore.

## Skills Required
swift, xcodegen

## Acceptance Criteria
- [x] HealthStore's target depends on `.product(name: "HealthCoreReferenceData", package: "HealthCore")`, and `BarcodeFoodStore.swift` imports it with its defaults unchanged.
- [x] `project.yml`'s `HealthTracker` target lists `products: [HealthCore, HealthCoreReferenceData]`; the watch target stays on `package: HealthCore`.
- [x] App files that use `bundled` import `HealthCoreReferenceData`.
- [x] The app builds for iOS and macOS on a Mac VM or CI with no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XcodeGen package products; SwiftPM package dependencies.

## Input Dependencies
Task 1's product.

## Output Artifacts
Built apps whose bundles carry the data only in iOS and macOS.

## Implementation Notes
<details>
Don't commit the generated Xcode project. Run `xcodegen generate` on the Mac VM.
</details>
