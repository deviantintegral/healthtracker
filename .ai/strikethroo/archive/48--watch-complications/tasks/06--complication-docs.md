---
id: 6
group: "docs"
dependencies: [2, 3, 4, 5]
status: "completed"
created: 2026-12-09
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Document the complications

## Objective
Update README.md and CLAUDE.md for the complications, as plan 48's Documentation section lists.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README "Apple Watch": a Complications bullet (circular, rectangular, inline and corner; calories left against the goal, eaten without one, in the iPhone's unit; after midnight they keep the previous day's numbers until the iPhone sends new ones; "—" with no data; tap opens Today; the iPhone pushes updates within watchOS's daily budget). Remove "complications" from the "No …" sentence.
- [ ] README signing setup: the `HEALTHTRACKER_WATCH_APP_GROUP` setting in `Config/Local.xcconfig`, and that a personal team changing the bundle ID changes it too.
- [ ] CLAUDE.md Apple Watch rules: the widget extension `HealthTrackerWatchWidgets` links HealthCore only; the watch app saves only the latest snapshot to the App Group for it; the group ID comes from the build setting; the complication's text lives in HealthCore's `WatchComplication`.
- [ ] Text follows `docs/ui-text.md`; `grep -n -i "complication" README.md CLAUDE.md` shows the updated wording.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only. Match each file's existing tone and bullet style.

## Input Dependencies
Tasks 2–5 (final names: setting, target, type).

## Output Artifacts
Updated README.md and CLAUDE.md.

## Implementation Notes
<details>
Check the real names in the code before writing them (`grep -rn HEALTHTRACKER_WATCH_APP_GROUP Config project.yml`, `ls HealthTrackerWatchWidgets`).
</details>
