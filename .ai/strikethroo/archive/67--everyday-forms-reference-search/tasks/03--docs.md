---
id: 3
group: "docs"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - documentation
complexity_score: 1
execution_profile: "docs-and-config"
---
# Document the everyday-form ranking

## Objective
Update README "Reference foods" > Search and add a CLAUDE.md convention line.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README Search bullet says plain staple searches show everyday forms first and processed forms come after plain ones of the same match.
- [ ] CLAUDE.md line: the list and qualifier rule live in HealthCore's `EverydayForms` next to `ReferenceCatalogue`, list IDs only, checked by `BundledCatalogueTests`.
- [ ] `git diff --stat` shows only README.md and CLAUDE.md for this task.

## Technical Requirements
Follow `docs/ui-text.md` voice for README prose.

## Input Dependencies
Task 1 (names).

## Output Artifacts
README.md, CLAUDE.md.

## Implementation Notes
<details>
Keep each addition to one or two sentences.
</details>
