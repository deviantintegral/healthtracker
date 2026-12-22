---
id: 4
group: "settings"
dependencies: [1]
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 3
execution_profile: "standard-implementation"
---
# Reminders Text and Build Number

## Objective
Say when reminders are sent, and show the build number in Settings > About.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [x] The footer reads "Reminders are sent when you haven’t logged that meal or your weight by the time you set. If you don’t open HealthTracker for 7 days, reminders stop until you come back.", with 7 from `ReminderPlanner.windowDays`.
- [x] Settings > About shows "0.1.0 (build)" in Release builds and the commit in Debug builds.
- [x] The Mac's About panel shows the build number once in Release builds and the commit in Debug builds.
- [x] `ReminderTests` and `AboutVersionTests` pass on a Mac VM.

## Technical Requirements
`RemindersSettingsSection.swift`, `SettingsView.swift` (`Bundle.displayVersion`), `AboutSettingsView.swift`, `HealthTracker/App/AboutCommands.swift`.

## Input Dependencies
Task 1's `BuildVersion.display`.

## Output Artifacts
The updated text and version.

## Implementation Notes
<details>
<summary>Guidance</summary>

- `AboutCommands` uses `displayVersion == marketingVersion` to mean "no commit". With build numbers in `displayVersion` that's no longer true: decide on the commit itself, and leave Release builds the standard panel, which adds the build number.
- `CFBundleVersion` is the key. Backups keep recording `marketingVersion`.
- Update doc comments that describe the old format.
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
