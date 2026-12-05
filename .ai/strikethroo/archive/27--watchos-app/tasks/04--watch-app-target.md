---
id: 4
group: "watch"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - xcodegen
complexity_score: 5
---
# Watch app target

## Objective
Add `HealthTrackerWatch/` (Today, Log and Weight screens in a vertical-paging `TabView`, and a session model that caches the last snapshot) and its `project.yml` target (watchOS 26.0, `ca.furrypaws.healthtracker.watchkitapp`, embedded in the iOS app only, with the release-please version marker).

## Skills Required
SwiftUI on watchOS, XcodeGen.

## Acceptance Criteria
- [ ] `xcodegen generate` then `xcodebuild build` for `generic/platform=iOS Simulator` produces `HealthTracker.app/Watch/HealthTrackerWatch.app` with `MinimumOSVersion` 26.0; the macOS app has no Watch folder.
- [ ] No build warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Links HealthCore only. A Digital Crown picker using HealthCore's picker rules, adjustable with VoiceOver.

## Input Dependencies
Task 1.

## Output Artifacts
The watch app.

## Implementation Notes
<details>
If XcodeGen can't embed the watch app, use a copy-files phase and say so in the PR.
</details>
