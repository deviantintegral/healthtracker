---
id: 5
group: "ui-text"
dependencies: [1, 2, 3, 4, 6, 7]
status: "completed"
created: 2026-12-16
skills:
  - swift
  - testing
complexity_score: 5
complexity_notes: "Mechanical, but spans the app and five packages and their tests; runs after the other code tasks so their strings are covered."
execution_profile: "demanding"
---
# Convert straight apostrophes to curly across shown text

## Objective
Make every straight apostrophe the check reports curly, allowlist the strings that must stay straight, and update the tests that compare them, so `check-ui-apostrophes.sh` passes (plan 80, "Curly Apostrophes and Their Check", item 3; finding D14).

## Skills Required
Swift; package and UI test updates.

## Acceptance Criteria
- [ ] `bash .github/scripts/check-ui-apostrophes.sh` exits 0.
- [ ] Allowlist entries exist only for: Foundation Models prompts in `Packages/LabelScanning` (`FoundationModelLabelReader`, `FoundationModelRecipeReader`, and any other prompt text), `SpokenFoodMatcher`'s spoken-name data, `RecipePageText`'s recipe-page patterns, and Siri invocation phrases if any contain `'`; each entry has a reason.
- [ ] `HealthTracker/Foods/FoodForm.swift`'s `"For example \"1 cup\" …"` uses “1 cup”.
- [ ] Only the apostrophe (and that one quote pair) changes; no wording changes, including strings plan 77 owns.
- [ ] Tests comparing changed strings are updated: `cd Packages/HealthCore && swift test` passes on Linux; on the Mac VM `scripts/mac-vm/run.sh packages` passes; UI tests matching changed text are updated (`grep -rn "[A-Za-z]'[A-Za-z]" HealthTrackerUITests` reviewed for matches against app text).
- [ ] `HealthTracker/Info.plist` stays preprocessor-safe (CLAUDE.md rule) and `scripts/mac-vm/run.sh build` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
A scripted replacement (for example `perl -CSD -pi -e "s/(?<=[A-Za-z])'(?=[A-Za-z])/’/g"` on listed lines only), then review of every changed line.

## Input Dependencies
Task 4's script and allowlist; tasks 1, 2, 3, 6 and 7 done, so their new strings are swept too.

## Output Artifacts
A converted tree that passes the check.

## Implementation Notes
<details>
- Drive the edit from the script's output (`path:line`), not a blind repo-wide replace, so comments and allowlisted lines stay untouched.
- A leading or trailing apostrophe (e.g. `'s` after an interpolation, or `users'`) needs ’ too; review lines the regex skipped.
- Log messages (`Logger`, `print`) are converted too; that is harmless.
- HealthCore tests for `SiriAnswers`, `LabelChecks`, `Reminders` notification text, `WatchLogRequest`; HealthIntents tests for `SiriActions`; LabelScanning tests for `ScanFailure`; HealthStore tests if any compare messages. Search each package's `Tests/` for the old strings.
- Don't change model prompts: plan 37 depends on the exact prompt.
- Merge `main` and re-run the check before marking the PR ready: strings merged meanwhile must pass too.
- Tests: "write a few tests, mostly integration"; no new tests here, only updates.
</details>
