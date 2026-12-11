---
id: 6
group: "docs"
dependencies: [4, 5]
status: "completed"
created: 2026-12-10
skills:
  - technical-writing
complexity_score: 4
execution_profile: "docs-and-config"
---
# README, CLAUDE.md and Strikethroo hooks for the new CI

## Objective
Describe the new CI behaviour where agents and readers look: README "CI", "UI test selection" and "UI test shards"; CLAUDE.md's UI tests and CI bullets plus the new rules; the Strikethroo hooks on iPad evidence.

## Skills Required
Technical writing in the repo's plain style.

## Acceptance Criteria
- [ ] README: the CI job list and time limits; the UI test selection table and bullets (core set, the cap and its deferral list in the step summary, iPad only with `ui-evidence`, the 4-hourly run when `main` changed, the quarantine list and its non-blocking step, the docs-only skip after a green run, `scripts/check-ui-test-map.sh`); "UI test shards" (full runs only); one sentence on the trade-off (a PR no longer proves every screen works; the next full run on `main` finds a regression).
- [ ] CLAUDE.md: the "UI tests" and CI bullets rewritten for the core set, the cap, two Apple jobs, the 4-hourly run, the quarantine list and the label's role. New rules: flake claims (only with a link to a `main` run where the same test failed without the change; then a quarantine PR, not a re-run; without the link the failure is the PR's; never merge past a red required check); don't merge `main` into a ready PR unless GitHub reports a conflict; a coordinating agent sets a wake-up timer for each delegated stream and re-sets it until the stream reports; push the plan-archive commit with the last code push or after the run is green; run `scripts/check-ui-test-map.sh` before pushing a change to the map, a UI test class or a feature folder.
- [ ] `.ai/strikethroo/config/hooks/POST_PLAN.md` and `POST_EXECUTION.md` (where they mention the iPad job): iPad evidence needs the `ui-evidence` label; add it once when the code is final, re-run, remove it after.
- [ ] No mention of plan 65's `ui-test-budget.sh`; `docs/mac-vm.md` untouched.
- [ ] Verification: `grep -n "check-ui-test-map.sh" CLAUDE.md README.md` finds both files; the README/CLAUDE.md text no longer says a shared or unmapped path runs every gate test.

## Technical Requirements
Markdown only.

## Input Dependencies
The final behaviour of tasks 2–5 (read the diff against `origin/main` for `.github` and `scripts`).

## Output Artifacts
Updated README.md, CLAUDE.md and hooks.

## Implementation Notes
<details>
Plan 63 "Rules and documentation" and "Documentation". Keep CLAUDE.md edits minimal and in its style (bullets, short plain sentences). The core set: SmokeTests, LoggingFlowTests, AddFoodTests, TodayTests. The cap: 450 table seconds (about 9 to 11 minutes). 4-hourly runs at 00, 08, 12, 16 and 20 UTC; nightly at 04:00 UTC. Don't commit; the coordinator commits.
</details>
