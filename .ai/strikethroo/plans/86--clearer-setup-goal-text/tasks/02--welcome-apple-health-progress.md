---
id: 2
group: "welcome"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Apple Health Page: Purpose and Progress

## Objective
Say what connecting Apple Health is for, and show that it's working while the first sync runs.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [x] The page reads: "HealthTracker can read your weight and activity from Apple Health, to help manage your daily calorie goal. It can also write the weights and food you log back to Apple Health, so you can see them in other apps."
- [x] While connecting, a progress indicator labelled "Connecting to Apple Health…" and "This can take a minute." show; Back is hidden, Skip Setup is disabled and the sheet can't be dismissed.
- [x] When connecting finishes (granted, denied or failed) the welcome moves to the next page with Back and Skip Setup working.
- [x] `WelcomeTests` passes on the iOS VM, with the connecting state checked if the UI test build can hold it.

## Technical Requirements
`HealthTracker/Onboarding/WelcomeView.swift` (`appleHealth`, `connectHealth()`, `isConnecting`, `skipSetup`), `HealthTrackerUITests/WelcomeTests.swift`.

## Input Dependencies
None.

## Output Artifacts
The updated page.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Use `.navigationBarBackButtonHidden(isConnecting)` and `.interactiveDismissDisabled(isConnecting)`. Keep Connect Apple Health and Not Now disabled as now.
- Give the progress view an identifier (`welcome-connecting`) and announce it to VoiceOver.
- See how UI tests stub Health (`grep -rn "gateway" HealthTracker/App HealthTracker/Health`). If a stub gateway exists, a small launch argument that delays it makes the state testable and photographable. If none does, don't build one: say so in the task's result.
- Note 6 of the plan (no Daily Goal footer in the welcome) belongs to task 3.
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
