---
id: 11
group: "stop-3"
dependencies: [8]
status: "completed"
created: 2026-12-10
skills:
  - technical-writing
  - ci-log-analysis
complexity_score: 4
execution_profile: "docs-and-config"
---
# Stop 3: final report, verdict and drafted rule

## Objective
After the first full passing run on `main` containing the plan's last merged PR (task 10 if the user continued, else PR 1 alone), write the final report: the verdict per bar part per platform, other measurements, costs, what the pilot did not show, and a drafted CLAUDE.md rule marked supported or not by the verdict. Refresh the pool classes' durations lines. Stop for the user's accept or reject.

## Skills Required
Technical writing; CI log analysis.

## Acceptance Criteria
- [ ] Verdict computed by `measure.sh` from the baseline and after runs; matches the report.
- [ ] Drafted rule in the report only, never added to CLAUDE.md.
- [ ] `ui-test-durations.txt` lines for the pool classes refreshed per the file's header rule, in its own PR.
- [ ] Answer line awaiting the user.

## Technical Requirements
`measure.sh`, `gh run download` for `ui-media` comparisons (plan Self Validation 7-12).

## Input Dependencies
Task 8 (and task 10 when the user continued).

## Output Artifacts
The Stop 3 section of `evaluation-report.md`.

## Implementation Notes
<details>
- Plan: "Stop 3: the final report", "Success Criteria", "Self Validation".
</details>
