---
id: 2
group: "app"
dependencies: [1]
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - cloudkit
complexity_score: 6
complexity_notes: "Kept whole: the watcher, the onboarding state and the sheet only make sense together, and splitting them would leave a phase that doesn't build a working app."
execution_profile: "demanding"
---
# Check iCloud before the welcome

## Objective
On a first launch in an iCloud build, show the check, then the full welcome, the Apple Health page alone, or the app.

## Skills Required
SwiftUI presentation and observation; CloudKit account status and Core Data's mirroring events.

## Acceptance Criteria
- [x] The paths in the plan's diagram work, driven by task 1's rule.
- [x] The check can only be left by Set Up Now, data arriving, or the rule giving up. Quitting during it doesn't record the welcome as seen.
- [x] Nothing watches iCloud in builds without it, once the welcome was seen, or under `-ui-testing`.
- [x] `scripts/mac-vm/run.sh build` has no warnings, and a build with `HEALTHTRACKER_CLOUDKIT=YES CODE_SIGNING_ALLOWED=NO` compiles.

## Technical Requirements
`NSPersistentCloudKitContainer.eventChangedNotification`, `.NSPersistentStoreRemoteChange`, `CKContainer.accountStatus()`. Main-actor state; Swift 6 concurrency without warnings.

## Input Dependencies
Task 1. Plan 86 merged into this branch.

## Output Artifacts
A UI-test launch argument that scripts the iCloud result, for task 4.

## Implementation Notes
<details>
- New `HealthTracker/Onboarding/ICloudArrival.swift`: `@Observable @MainActor` class holding the facts. Create and start it in `HealthTrackerApp.init` before `AppStore.makeContainer()` and give it the container after. Start it only when `AppStore.isCloudKitBuild`, not UI testing, and the welcome is unseen with `tipGeneration == 0`.
- Import events: `event.type == .import`, `endDate != nil`, `succeeded`. Then check for user data, and if there is none wait about 5 seconds and check again before setting `importFinished`. Ignore failed events.
- Remote changes: check for user data again. Stop all observers and tasks once data exists or waiting stopped.
- Account status `.available` maps to available; `.couldNotDetermine`, `.temporarilyUnavailable` and errors to unknown; the rest to unavailable.
- `Onboarding` keeps the single-window claim. The sheet is requested for `checkingICloud`, `appleHealthOnly` and `full`; `none` on an unseen welcome records it as seen without a sheet, tips unchanged. `RootView`'s sheet shows the check view, `WelcomeView`, or `WelcomeView` limited to Apple Health. While checking, use `interactiveDismissDisabled`, and make `onDismiss` call `finishWelcome` only when the check was over.
- On iOS the rule needs `healthSync.isAvailable` and `isConnected`; on the Mac both are false.
- Check view: a `ProgressView`, title "Checking iCloud for your data…", one line "If you use HealthTracker on another device, your data will appear here." and Set Up Now (`welcome-set-up-now`, default action). Same size as the welcome on the Mac. Announce it to VoiceOver.
- Apple Health alone: the page as the stack's root, no step count, no Skip Setup.
- UI tests: `-icloud-check` with `arrives`, `none` or `waiting`, read only under `-ui-testing`. `arrives` inserts a realistic profile and weight through HealthStore's helpers after about 2 seconds.
- Follow `docs/ui-text.md`.
</details>
