---
id: 2
group: "project"
dependencies: []
status: "in-progress"
created: 2026-12-29
skills:
  - xcodegen
  - ci
complexity_score: 5
execution_profile: "demanding"
---
# Project: the widget extension, its App Group and the unsigned build

## Objective
Add the `HealthTrackerWidgets` extension and the App Group to the project, and prove that CI's unsigned Mac and iPhone builds accept them.

## Skills Required
xcodegen, ci

## Acceptance Criteria
- [ ] `project.yml` has one app-extension target for iOS and macOS, embedded in the app, linking HealthCore only, with Debug and Release bundle IDs and the release-please version marker.
- [ ] `HEALTHTRACKER_APP_GROUP` is defined once, with Debug and Release values and a `Local.xcconfig` override, and reaches the app's and extension's Info.plist and entitlements.
- [ ] The iOS extension's entitlements hold the App Group and `NSFileProtectionComplete`.
- [ ] `check-app-bundles.sh` checks the extension on both platforms and fails when it is missing.
- [ ] CI's macOS and iPhone builds pass with no warnings; the outcome, or the fallback used, is in the plan's Notes.
- [ ] `bash scripts/check-ui-test-map.sh` and `bash .github/scripts/check-ui-apostrophes.sh` pass with the new folders covered.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`project.yml`, `Config/`, seven app entitlements files and a new default Mac one, `HealthTrackerWidgets/`, `.github/scripts/`, `scripts/ui-strings.py`.

## Input Dependencies
None.

## Output Artifacts
A target the views and the updater build in.

## Implementation Notes
<details>
Try `scripts/mac-vm/run.sh build`; on exit 75 use CI. Fallbacks, in order: `REGISTER_APP_GROUPS` only from `Local.xcconfig`; no entitlements file for the unsigned Mac build.
</details>
