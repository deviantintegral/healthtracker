---
id: 8
group: "stop-2"
dependencies: [7]
status: "pending"
created: 2026-12-10
skills:
  - technical-writing
  - ci-log-analysis
complexity_score: 3
execution_profile: "docs-and-config"
---
# Stop 2: measure the import sheet and report

## Objective
After the first full passing run on `main` containing PR 1, write the stop 2 report and stop until the user says continue or stop.

## Skills Required
Technical writing; CI log analysis with `measure.sh`.

## Acceptance Criteria
- [ ] The Stop 2 section holds measured before and after for `RecipeImportTests` on both platforms (from `measure.sh`), tests retired, Linux tests added, lines moved, defects before and after merge, how the stop 1 projection held up, and an updated projection for the editor.
- [ ] An answer line awaiting the user; the task stays `in-progress` until the dated answer is recorded.

## Technical Requirements
`gh run list --branch main`, `measure.sh`.

## Input Dependencies
Task 7.

## Output Artifacts
The Stop 2 section of `evaluation-report.md`.

## Implementation Notes
<details>
- On "stop", the editor branch stays unmerged and no PR is opened for it; go to task 11 judging the import sheet alone.
</details>
