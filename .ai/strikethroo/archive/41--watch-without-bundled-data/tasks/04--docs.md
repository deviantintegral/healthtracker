---
id: 4
group: "docs"
dependencies: [1]
status: "completed"
created: 2026-12-05
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Update CLAUDE.md and README for the new paths

## Objective
Name the new data paths and record that the watch links HealthCore only.

## Skills Required
technical-writing

## Acceptance Criteria
- [x] CLAUDE.md's generated-files rule names `HealthCoreReferenceData/Resources/…`, and a rule says the watch links HealthCore only, never HealthStore or the data product.
- [x] README's reference foods, ODbL, regeneration and Apple Watch sections use the new paths.
- [x] `grep -rn "HealthCore/Resources" README.md CLAUDE.md` prints nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown.

## Input Dependencies
Task 1.

## Output Artifacts
Updated CLAUDE.md and README.md.

## Implementation Notes
<details>
Keep edits minimal and follow the existing wording.
</details>
