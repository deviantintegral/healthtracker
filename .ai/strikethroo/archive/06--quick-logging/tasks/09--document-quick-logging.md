---
id: 9
group: "docs"
dependencies: [6, 7]
status: "completed"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 2
---
# Document quick logging

## Objective
Describe quick logging in README.md and record the re-logging rule in CLAUDE.md.

## Skills Required
Technical writing.

## Acceptance Criteria
- [x] README: a short "Quick logging" note (recents, favourites, Log Again, Copy/Paste and Mac shortcuts) and a two-device sync checklist item for favourites.
- [x] CLAUDE.md: re-logging and pasting create entries only through `FoodEntry.relog` and the HealthStore helpers.
- [x] `grep -n "Quick logging" README.md` and `grep -n "FoodEntry.relog" CLAUDE.md` each find a match.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown.

## Input Dependencies
Tasks 6 and 7 (final names and shortcuts).

## Output Artifacts
README.md and CLAUDE.md updates.

## Implementation Notes
<details>

- Keep the existing README voice; UI text in Canadian spelling.
</details>
