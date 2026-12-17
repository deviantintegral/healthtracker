---
id: 2
group: "phase-1-evidence"
dependencies: [1]
status: "pending"
created: 2026-12-16
skills:
  - ui-review
complexity_score: 3
execution_profile: "docs-and-config"
---
# Record phase 1 results and open the phase 1 PR

## Objective
Look at every larger-text screenshot, record what each shows in the plan's "Phase 1 Results" section, and ship phase 1 as its own PR, leaving the plan active for phase 2.

## Skills Required
`ui-review`: judging layout at large text sizes from screenshots.

## Acceptance Criteria
- [ ] Screenshots are downloaded (`gh run download <run-id> -n ui-media`, or exported from the Mac VM's xcresult) and each one is opened and looked at.
- [ ] "Phase 1 Results" in `plan-81--larger-text-pass.md` replaces "_Not yet run._" with a table: screenshot name, OK or the problem (clipped, truncated, overlapping, unreachable control, bad wrap), and the responsible view and file. The known candidates (Log meal header, Log Again banner, Settings root rows from the existing Settings root screenshot) each get a row.
- [ ] Problems needing a product decision or owned by another open plan are listed as "issue" with the issue number once opened.
- [ ] The PR (title ≤ 64 characters, e.g. `test(ui): add larger text evidence for main screens`, checked with `printf '%s' "$T" | wc -m`) embeds every screenshot per POST_EXECUTION.md "Pull Request UI Evidence" and the same results table; `gh pr view <n> --json body` shows no `./` references left.
- [ ] Phase 2's tasks (3–6) stay `pending` and the plan stays in `plans/` (not archived).

## Technical Requirements
Follows POST_EXECUTION.md for embedding; CI green before merge.

## Input Dependencies
Task 1's test run and screenshots.

## Output Artifacts
The filled "Phase 1 Results" table, which phase 2's refinement (`st-refine-plan 81`) turns into concrete fixes.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Judge each screenshot at the largest size: is all text readable without truncation ("…") or clipping, does every control show and look tappable, do rows overlap, is anything pushed off-screen with no way to scroll to it?
- Name the SwiftUI view responsible (search the app for the element's accessibility identifier).
- Don't fix anything in this PR; it has no app code.
- After merge, run `st-refine-plan 81` so tasks 3–5 name the actual fixes.
</details>
