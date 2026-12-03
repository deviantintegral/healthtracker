---
id: 2
group: "project"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - xcodegen
  - apple-entitlements
complexity_score: 5
---
# Wire HealthStore and the CloudKit build switch into the project

## Objective
Add the HealthStore package to the generated project and introduce the `HEALTHTRACKER_CLOUDKIT` build setting, which selects the entitlements file and a Swift compilation condition, defaulting to off.

## Skills Required
xcodegen (`project.yml`, xcconfig layering), apple-entitlements (App Sandbox, iCloud/CloudKit, push).

## Acceptance Criteria
- [ ] `project.yml` declares the `HealthStore` local package, and the `HealthTracker` target depends on it.
- [ ] `Config/HealthTracker.xcconfig` sets `HEALTHTRACKER_CLOUDKIT = NO`, then optionally includes `Local.xcconfig`; `project.yml` uses it as the app target's config file for Debug and Release.
- [ ] `Config/Local.xcconfig` is ignored by the VCS ignore rules (checked with `check-ignore -v`), and `Config/Local.xcconfig.example` documents `HEALTHTRACKER_CLOUDKIT = YES` and `DEVELOPMENT_TEAM = …`.
- [ ] `HealthTracker/HealthTracker.entitlements` has App Sandbox, `com.apple.security.network.client` and `com.apple.security.files.user-selected.read-only`, and no `com.apple.developer.icloud-*` or `aps-environment` keys.
- [ ] `HealthTracker/HealthTracker-CloudKit.entitlements` has the same keys plus `com.apple.developer.icloud-services` = [CloudKit], `com.apple.developer.icloud-container-identifiers` = [`iCloud.ca.furrypaws.healthtracker`] and `aps-environment` = `development`.
- [ ] `CODE_SIGN_ENTITLEMENTS` and `SWIFT_ACTIVE_COMPILATION_CONDITIONS` derive from `HEALTHTRACKER_CLOUDKIT` (YES adds the `HEALTHTRACKER_CLOUDKIT` condition), with no source edits needed to switch.
- [ ] The iOS Info.plist declares `UIBackgroundModes` = [`remote-notification`].
- [ ] Python `plistlib` parses both entitlements files. XcodeGen isn't available on Linux, so the generated project is verified by CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- xcconfig variable indirection, for example:
  ```
  HEALTHTRACKER_CLOUDKIT = NO
  #include? "Local.xcconfig"
  HEALTHTRACKER_ENTITLEMENTS_NO = HealthTracker/HealthTracker.entitlements
  HEALTHTRACKER_ENTITLEMENTS_YES = HealthTracker/HealthTracker-CloudKit.entitlements
  CODE_SIGN_ENTITLEMENTS = $(HEALTHTRACKER_ENTITLEMENTS_$(HEALTHTRACKER_CLOUDKIT))
  HEALTHTRACKER_CONDITION_NO =
  HEALTHTRACKER_CONDITION_YES = HEALTHTRACKER_CLOUDKIT
  SWIFT_ACTIVE_COMPILATION_CONDITIONS = $(inherited) $(HEALTHTRACKER_CONDITION_$(HEALTHTRACKER_CLOUDKIT))
  ```
- Don't set `CODE_SIGN_ENTITLEMENTS` in `project.yml` target settings (target settings override the xcconfig).

## Input Dependencies
Task 1: `Packages/HealthStore` exists.

## Output Artifacts
Project wiring for tasks 3–5, and the `HEALTHTRACKER_CLOUDKIT` compilation condition.

## Implementation Notes
<details>
- `packages:` gets `HealthStore: { path: Packages/HealthStore }`; the app gets `- package: HealthStore`.
- `configFiles: { Debug: Config/HealthTracker.xcconfig, Release: Config/HealthTracker.xcconfig }` on the `HealthTracker` target.
- Background modes: commit a minimal hand-written `HealthTracker/Info.plist` containing only `UIBackgroundModes`, set `INFOPLIST_FILE` to it and keep `GENERATE_INFOPLIST_FILE: YES` so generated keys merge in. Exclude the plist from the target's sources. macOS ignores the key.
- Add `Config/Local.xcconfig` to the ignore file with a comment.
</details>
