---
id: 5
group: "verification"
dependencies: [4]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
  - technical-writing
complexity_score: 4
---
# macOS UI tests, screenshots and README

## Objective
Cover the per-slot flow with macOS UI tests and screenshots, and update the README's label scanning section.

## Skills Required
XCUITest and technical writing.

## Acceptance Criteria
- [ ] A macOS UI test with `-stub-label-scanner` takes the front and the panel with each slot's Take Photo… (stub camera), reads the label and reaches the pre-filled review, attaching numbered step screenshots.
- [ ] Screenshots of the stub camera, the camera's no-camera and denied states (via `-stub-camera-state`), and the sheet empty, with one and with both photos.
- [ ] Existing iOS scan tests unchanged and passing.
- [ ] README "Label scanning" describes per-slot buttons, Take Photo… with built-in, USB and Continuity Camera cameras, and the camera permission.
- [ ] `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/ScanFlowTests` passes.

## Technical Requirements
XCUITest helpers in `UITestSupport.swift` (`press`, `element`, `waitUntilSettled`, `attachScreenshot`).

## Input Dependencies
Task 4.

## Output Artifacts
An updated `ScanFlowTests.swift` and README.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Cover the critical user workflow (per-slot capture to review) and the camera's states; don't test framework behaviour. Never use swipeUp or swipeDown; no sleeps.
</details>
