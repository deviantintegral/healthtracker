---
id: 7
group: "docs"
dependencies: [4, 5, 6]
status: "completed"
created: 2026-12-29
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Docs: the guide page, AGENTS.md and developer pages

## Objective
Document the widget for users and the rules for developers, as the plan's Documentation section lists.

## Skills Required
technical-writing

## Acceptance Criteria
- [x] Every file in the plan's Documentation section is updated, and every relative link in the changed pages resolves.
- [x] AGENTS.md records the menu-command exception beside Siri's and stays accurate.
- [x] The guide's Limits lists what is unverified.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`docs/`, `README.md`, `AGENTS.md`, `Config/Local.xcconfig.example`.

## Input Dependencies
The finished behaviour of tasks 4 to 6.

## Output Artifacts
The pages the pull request ships.

## Implementation Notes
<details>
Read `docs/writing-guide.md` first. Keep edits to AGENTS.md and the READMEs small: plan 93 touches them.
</details>
