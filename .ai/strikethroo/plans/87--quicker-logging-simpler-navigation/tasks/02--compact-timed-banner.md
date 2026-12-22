---
id: 2
group: "logging"
dependencies: [1]
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 6
execution_profile: "standard-implementation"
---
# Compact Banner That Goes Away

## Objective
Replace the banner's card and close button with a slim capsule that dismisses itself.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [x] At standard text sizes the banner is one line: symbol, message (truncated in the middle), and Undo or Show Today as a text button. No close button.
- [x] It leaves after 5 seconds, counted afresh for each banner, or on a downward swipe on iOS.
- [ ] (Written, but not checked: UI tests can't turn VoiceOver or Switch Control on.) With VoiceOver or Switch Control on there's no timer, and a "Dismiss" accessibility action and escape close it.
- [x] At accessibility text sizes the message wraps with the action below, and nothing truncates.
- [x] Undo still reverses only the banner's own change.
- [x] A UI test with a short duration sees the banner leave without a press; `AddFoodTests`, `UndoTests`, `QuickLoggingTests` and `WeightGoalTests` pass on a Mac VM.

## Technical Requirements
`HealthTracker/Shared/ActionBanner.swift`, `UndoBanner.swift`; `HealthTracker/Log/EntryForm.swift`, `LogView.swift` (`bannerView`); tests using `*-dismiss` identifiers.

## Input Dependencies
Task 1 (same file, `LogView.swift`).

## Output Artifacts
The new `ActionBanner`.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Complexity 6: small view, but timing, gestures and accessibility meet here. Keep it all inside `ActionBanner`; callers pass a banner ID, message, action and `dismiss`.
- Timer: `.task(id:)` keyed on the banner's identity, `Task.sleep`, then `dismiss()` if not cancelled. No timer when `@Environment(\.accessibilityVoiceOverEnabled)` or `\.accessibilitySwitchControlEnabled` is true; include both in the task's ID.
- Under `-ui-testing`, no timer unless `-banner-seconds N` is given, so slow runners don't race it.
- Gesture on the capsule only: `DragGesture` with a small minimum distance, dismissing past a downward threshold. Check in Add Food's sheet that it doesn't drag the sheet.
- Use the system's material or glass capsule and the accent colour for the action; 44-point hit area with `minimumHitTarget()`.
- Drop the dismiss identifier from the tuple and every caller. Replace the doc comment that says it never times out, and the matching comments in `LogView` and `EntryForm`.
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
