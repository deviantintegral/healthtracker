---
id: 5
group: "stop-1"
dependencies: [1, 2, 3, 4]
status: "in-progress"
created: 2026-12-10
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Stop 1: write the go/no-go report and open draft PR 1

## Objective
Write the stop 1 report into `evaluation-report.md`, open pull request 1 as a draft holding only the target, the import sheet model and its tests (plus the plan folder's tasks, report, ledger and script), send the report to the user, and stop until the user's dated answer is recorded.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] The Stop 1 section holds: the baseline (task 1); per model, the state and rules absorbed, what stayed in the view and why, and the live-label finding; the Linux tests (count, run time) and the draft ledger; a projection against the bar per platform (which tests would retire, seconds, reachable or not), computed by script; the Mac VM result or "unverified" with the reason; and a recommendation (go, go for the import sheet only, or no-go).
- [ ] An answer line awaiting the user: `**User's answer (date):** pending`.
- [ ] Draft PR 1 is open against `main` with a Conventional Commits title of 64 characters or fewer and a body with Summary, what changed and why, Verification (what ran, results, **unverified**), Screenshots: None, and the stop 1 summary. The editor branch has no PR.
- [ ] This task stays `in-progress` until the user's answer is recorded with its date. No later-stage task starts before that.

## Technical Requirements
`gh pr create --draft`; count the title with `printf '%s' "$TITLE" | wc -m`.

## Input Dependencies
Tasks 1-4.

## Output Artifacts
The Stop 1 section of `evaluation-report.md`; draft PR 1.

## Implementation Notes
<details>
- Plan section "The three stops": no agent or coordinator answers for the user. Without an answer the plan stays stopped.
- Be candid: planning estimated 1-4 tests retired and that the bar may be missed on macOS.
- All arithmetic by script.
</details>
