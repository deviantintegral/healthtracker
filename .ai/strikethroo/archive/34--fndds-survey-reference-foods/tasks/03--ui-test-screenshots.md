---
id: 3
group: "ui"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - xcuitest
complexity_score: 3
---
# Screenshot a dish search and an FNDDS Source row

## Objective
Extend `ReferenceFoodsTests` to search a dish, show the "USDA Survey" tag, copy an FNDDS food and check its Source row, with screenshots on iOS and macOS.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] The test searches "chicken stir fry", finds an FNDDS row, copies it, and asserts the Source row reads "USDA FoodData Central, Survey (FNDDS) · food code …".
- [ ] Two new numbered "Reference" screenshots are attached.
- [ ] `ReferenceFoodsTests` passes on a Mac VM for macOS and iOS (`scripts/mac-vm/run.sh … -only-testing:`), or CI.

## Technical Requirements
`HealthTrackerUITests/ReferenceFoodsTests.swift`.

## Input Dependencies
Task 2's catalogue IDs.

## Output Artifacts
Screenshots for the PR.

## Implementation Notes
<details>
Use the existing `search`, `press`, `scrolledTo` and `cancelSheet` helpers. Never use swipes. The UI tests run in en_CA, so FNDDS rows rank after CNF.
</details>
