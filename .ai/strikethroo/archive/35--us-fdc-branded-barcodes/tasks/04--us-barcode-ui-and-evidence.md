---
id: 4
group: "app"
dependencies: [3]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - xcuitest
complexity_score: 4
---
# US barcode hit in the app, with UI test evidence

## Objective
Show a US barcode hit and its Source row, and credit FDC Branded Foods in Food Data Sources, with UI tests that pin the region.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [ ] A UI-testing-only `-barcode-region` launch argument sets the lookup region; existing barcode tests pin CA.
- [ ] A US-region test scans Fruity Cheerios (in both files), sees FDC's name, saves, and the food's Source row reads FoodData Central Branded Foods; a CA-region run gets Open Food Facts' name.
- [ ] Food Data Sources lists the FDC Branded Foods barcode credit.
- [ ] The tests pass on the Mac VM (`-only-testing:`) or CI; screenshots on iOS and macOS go in the PR.

## Technical Requirements
`HealthTracker/Scanning`, `HealthTracker/App/UITestSeed+Barcodes.swift`, `HealthTrackerUITests/BarcodeTests.swift`.

## Input Dependencies
Task 3's bundled file.

## Output Artifacts
UI test screenshots for the PR.

## Implementation Notes
<details>
Use the shared helpers (`scroll(to:in:)`, `waitUntilSettled`, wait helpers); no swipes or sleeps. Tests: a few, mostly integration, per the test philosophy.
</details>
