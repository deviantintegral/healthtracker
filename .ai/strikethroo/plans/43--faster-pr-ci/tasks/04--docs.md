---
id: 4
group: "docs"
dependencies: [2, 3]
status: "completed"
created: 2026-12-06
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Document the selection, the draft rule and the VM option

## Objective
Update the README ("CI", "UI test selection"), CLAUDE.md (the UI tests, CI, Mac VM and PR bullets) and `docs/mac-vm.md` as the plan's Documentation section lists.

## Skills Required
technical-writing.

## Acceptance Criteria
- [ ] The README describes the gate rule, the map's place and its check, the draft rule, `ui-evidence` as the override and the push-to-main report.
- [ ] CLAUDE.md's bullets match the plan's Documentation section.
- [ ] `docs/mac-vm.md` describes `--changed`.
- [ ] Every statement matches the committed workflow and scripts (read them side by side).

## Technical Requirements
Markdown.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
README.md, CLAUDE.md and docs/mac-vm.md.

## Implementation Notes
<details>
Check that `.ai/strikethroo/config/hooks/POST_PLAN.md` still holds; change it only if it says every gate test runs on PRs.
</details>
