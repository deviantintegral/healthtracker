---
id: 3
group: "goals"
dependencies: [1]
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Goal and Profile Text

## Objective
Shorten the goal and profile text, say "calories" in sentences, and make the values in them stand out.

## Skills Required
swiftui, xcuitest

## Acceptance Criteria
- [x] Profile's footer reads "Used to initially estimate your maintenance calories."
- [x] In every result sentence the goal weight, dates and daily goal are bold.
- [x] The footnote reads "Your maintenance is currently estimated to be about **2,090 calories** a day, from your profile." or "…, from your last 28 days.", with the number emphasised, and nothing shows without an estimate.
- [x] Result, goal warning and later-date sentences use the sentence form of energy; fields and rows still show kcal or kJ.
- [x] The welcome's Daily Goal section has no footer; My Goals keeps it.
- [ ] `WeightGoalTests`, `WelcomeTests` and `SettingsTests` pass on a Mac VM.

## Technical Requirements
`WeightGoalResultSection.swift`, `WeightGoalSettingsSection.swift` (`CalorieGoalWarningRow`), `GoalSettingsSection.swift`, `ProfileSettingsSection.swift` in `HealthTracker/Settings/`; `WelcomeView.swift` (`weightGoal` only); `WeightGoalTests.swift`, `WelcomeTests.swift`.

## Input Dependencies
Task 1's sentence form.

## Output Artifacts
The updated sections.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Interpolate styled `Text` values into one localised `Text` ("To reach \(Text(weight).bold()) by …"). Don't build sentences by joining pieces, and don't put Markdown around interpolated values.
- The footnote is secondary text in a footer: emphasise with weight and the primary colour.
- Hide the footer with a parameter on `GoalSettingsSection` (default shows it).
- Tests that wait for "1,200 kcal a day" or "profile" need the new text.
- Task 2 edits another part of `WelcomeView.swift` at the same time: touch only `weightGoal`.
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
