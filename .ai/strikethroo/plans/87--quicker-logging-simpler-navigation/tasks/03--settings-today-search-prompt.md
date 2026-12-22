---
id: 3
group: "navigation"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 3
execution_profile: "standard-implementation"
---
# Settings on Today Only and the Search Prompt

## Objective
Show the Settings button on Today only, and say that Foods searches all foods.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [x] On iPhone and iPad the Settings button is on Today and on no other tab; it still opens the window's one Settings sheet.
- [x] Foods' search field reads "Search All Foods".
- [ ] `SettingsTests` checks the button is on Today and absent from the other tabs, and passes on the iOS VM with `FoodsTests` or the class that covers Foods' search.

## Technical Requirements
`HealthTracker/App/RootView.swift` (iOS `content`), `HealthTracker/Foods/FoodsView.swift`, `HealthTracker/Foods/FoodSearchScope.swift`, `HealthTrackerUITests/SettingsTests.swift`, `UITestSupport.swift`.

## Input Dependencies
None.

## Output Artifacts
None used by other tasks.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Condition the `ToolbarItem` on `section == .today` and shorten the comment to why. The sheet stays on the `TabView`.
- `showSettings` already switches to Today when the button isn't found; make that the normal path without a 10-second wait on other tabs, and fix the comments that say every tab has it. `closeSettings` waits for `open-settings`, which now needs Today showing.
- The recipe editor's ingredient picker keeps "Search Foods" (plan 76 owns it).
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
