---
id: 6
group: "docs"
dependencies: [2, 4, 5]
status: "completed"
created: 2026-12-05
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Documentation and hooks

## Objective
`POST_PLAN.md`, `POST_EXECUTION.md`, CLAUDE.md, README ("CI", "Build warnings") and `docs/mac-vm.md` describe the evidence rule, the selection, the label, the nightly run, the limits, the warnings check's place, the `build` preset, `--evidence` and the cleanup.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] Each document in the plan's Documentation section is updated. README's "one run reports both" sentence goes. The `docs/mac-vm.md` timing table's test counts are current.
- [ ] `grep -rn "so CI produces them" .ai/strikethroo/config CLAUDE.md README.md docs` finds nothing stale.

## Technical Requirements
Markdown.

## Input Dependencies
Tasks 2, 4 and 5.

## Output Artifacts
Updated documents.

## Implementation Notes
<details>
Match the repository's plain, short style.
</details>
