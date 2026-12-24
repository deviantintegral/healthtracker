---
id: 12
group: "verification"
dependencies: [11]
status: "completed"
created: 2026-12-22
skills:
  - data-analysis
  - technical-writing
complexity_score: 5
execution_profile: "demanding"
---
# Final run: measure, decide the brand sentence, and report

## Objective
Get the user's final evaluation run, check it against the plan's success criteria, apply the brand-sentence rule, record the measured result, and give the user what they need to confirm in the PR.

## Skills Required
data-analysis (comparing two runs' recordings and reports), technical-writing (the PR description and the fixtures README).

## Acceptance Criteria
- [x] The user has been asked to run `LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation` on the branch and to push the refreshed recordings with `latest-report.md`'s text (the report is not committed; it goes in the PR). This task waits for them.
- [x] Success Criterion 1 is checked field by field against task 4's recordings: no field that was right in every run is wrong in any run, and each of the six nutrient misses is right or flagged in every run. Every field that changed, in either direction, is listed.
- [x] Success Criterion 2: flag recall, flags by reason, and whether the Old El Paso name has no "Doritos" or is flagged.
- [x] Brand sentence: if brands are not better than in the first run, or any other field is worse, the sentence is removed from the `brand` guide, the user is asked for a third run, and its recordings replace the second's. Otherwise it stays. The PR says which happened and why.
- [x] If names got worse without their examples, the PR says so with each name before and after, and the user is asked whether to keep the change. Nothing is reverted without their answer.
- [x] If both reports don't name the same macOS version, the user is asked to run the evaluation on `main` too, and that run is the baseline.
- [x] The replay test's known-miss list matches the final recordings, and `cd Packages/HealthCore && swift test` passes.
- [x] `LabelScanningEvaluation/Fixtures/README.md` states the measured accuracy (date, macOS version, fields right, flags) in place of "scanning accuracy is **not measured**".
- [x] The PR description has: every run's report, the field-by-field comparison, the right values each flag reason flagged (for the user to judge noise), task 3's expected-values list for confirmation, the screenshots from task 10 (from CI's `ui-media` artifact, embedded as `POST_EXECUTION.md` "Pull Request UI Evidence" describes), and what is **unverified**.
- [x] Once the user confirms the expected values in the PR, every `expected.json` has `"status": "verified"` and no `note` saying it is a draft; the fixtures README no longer calls them drafts. Until they confirm, they stay `draft` and the PR says so.
- [x] Anything still wrong is listed in the PR and filed as a new issue; the PR body carries `Closes: #175`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
The recordings, the evaluation's reports, `gh` (PR body, attachments, a new issue), `FoundationModelLabelReader.swift` (only to remove the brand sentence), the replay test's known-miss list.

## Input Dependencies
Tasks 1 to 11, the user's final run, and the user's confirmations in the PR.

## Output Artifacts
Final recordings, the measured result in the fixtures README, verified expected values, and a PR description the user can act on.

## Implementation Notes
<details>

- Only the user's Mac can run the evaluation. Ask once, clearly, with the command; don't poll. Wait for the pushed recordings.
- Compare runs with the recordings, not by reading two Markdown reports: build both drafts (task 8's replay does this) and diff the scores field by field.
- "Brands better": more fixtures with the brand right in every run than in the first run. "Any other field worse": any non-brand field right in every run of the first run and wrong in any run of the final run.
- The cross-check can't change the model's output, so a name or brand that differs between the first and final runs comes from the instruction changes (or from OCR varying, which the recordings show). Say which.
- Flag noise has no threshold in the plan: list, by reason, each flagged value that was right, and let the user decide in the PR whether a reason is too noisy.
- PR title: Conventional Commits, 64 characters or fewer (`printf '%s' "$TITLE" | wc -m`). The PR stays a draft until the Mac VM or CI runs are green and the final run is in; mark it ready then. Never merge without CI passing.
- `Refs:` never closes an issue; `Closes: #175` does. Avoid "fixes", "closes" or "resolves" before any other issue number in the body.
- If the stop conditions in the criteria are hit (a right field went wrong and the cause isn't the brand sentence), set this task to `needs-clarification` and ask the user; don't loosen the replay test.

</details>
