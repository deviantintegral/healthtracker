---
id: 9
group: "verification"
dependencies: [7, 8]
status: "completed"
created: 2026-12-03
skills:
  - xcuitest
complexity_score: 4
---
# UI test for the stubbed scan flow on iOS and macOS

## Objective
Prove the scan entry points are reachable and that a stubbed scan produces a pre-filled form with a flagged field that saves a Food, with screenshots and a screen recording for the PR.

## Skills Required
xcuitest.

## Acceptance Criteria
- [x] `ScanFlowTests` launches with `-stub-label-scanner YES`, opens the scan from Foods (iOS: `scan-label`, then `capture-use-sample`; macOS: the same toolbar path in stub mode), waits for the pre-filled form, asserts the name field and a `flag-…` element exist, saves, and asserts the Food row exists.
- [x] Screenshots attached: the Foods toolbar with the scan entry point, and the pre-filled form with a flagged field, per platform.
- [x] The flow is recorded as a video attachment where XCTest supports screen recording; if not supported on a platform, the test says so in a comment and the PR says so.
- [x] CI passes on macOS and the iOS Simulator; `ui-media` contains the new attachments.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCTest UI testing, existing helpers in `HealthTrackerUITests/UITestSupport.swift`.

## Input Dependencies
Tasks 7 and 8 (entry points and stub mode).

## Output Artifacts
Screenshots and video in CI's `ui-media` artifact for the PR.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- One test covers the whole flow; don't add per-step tests.
- The thumbnail assertion is added by task 12.
</details>
