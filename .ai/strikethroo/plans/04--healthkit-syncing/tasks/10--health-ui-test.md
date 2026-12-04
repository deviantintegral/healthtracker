---
id: 10
group: "verification"
dependencies: [9]
status: "completed"
created: 2026-12-03
skills:
  - xcuitest
complexity_score: 3
---
# UI test for the Health pane and a read-only Health weight

## Objective
Extend the UI tests to open Settings > Apple Health and the Weight screen with one Health-sourced row from the fake gateway, confirm the row can't be edited or deleted, and attach screenshots.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] A new `HealthUITests` test launches with `-fake-health YES` (plus plan 3's launch arguments), connects, and screenshots "Apple Health" on iOS and the macOS explanation pane.
- [ ] On the Weight screen, the `weight-row-health` row shows the fake source name; on iOS swiping it shows no Delete button, and on macOS its context menu has no Delete item. Screenshot "Health weight".
- [ ] CI passes on macOS and the iOS Simulator, and the `ui-media` artifact contains the three screenshots per platform.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Reuse plan 3's `UITestSupport.swift` helpers (`launchApp`, `element`, `press`, `select`, `attachScreenshot`), including its macOS waits.

## Input Dependencies
Task 9.

## Output Artifacts
Screenshots for the PR description.

## Implementation Notes
<details>

- Test philosophy: one scenario test; don't duplicate plan 3's logging flow.
- `launchApp()` may need an `arguments:` parameter for the extra flag.
</details>
