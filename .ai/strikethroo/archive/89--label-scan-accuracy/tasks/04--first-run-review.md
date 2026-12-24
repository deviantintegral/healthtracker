---
id: 4
group: "verification"
dependencies: [2, 3]
status: "completed"
created: 2026-12-22
skills:
  - swift
  - data-analysis
complexity_score: 4
execution_profile: "standard-implementation"
---
# First run: recordings and what they show

## Objective
Get the user's first evaluation run onto the branch, and decide from its recordings whether the plan's three assumptions hold before any cross-check code is written.

## Skills Required
data-analysis (reading the recordings and the report), swift (one small conditional fix in the LabelScanning package).

## Acceptance Criteria
- [ ] The user has been asked to run `LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation` on the branch (which has tasks 1 to 3 only) and to push the five `recording.json` files, or attach them to the PR. This task waits for them; it never invents or hand-writes a recording.
- [ ] All five `LabelScanningEvaluation/Fixtures/*/recording.json` files are committed, and `cd Packages/HealthCore && swift test` passes with them.
- [ ] A comment on the implementation PR gives, for each wrong field in each run: the OCR line, the model's row, the stage that lost it, and any difference from #175's report of 2026-12-22.
- [ ] The comment answers the three assumptions (see notes) with the evidence for each.
- [ ] Stop rule: if OCR has a clear line for fewer than 4 of the 6 missed nutrient rows, set this task's status to `needs-clarification`, tell the user what the recordings show, and stop. Tasks 5 to 12 do not start.
- [ ] If the Doritos OCR difference comes from the app's own code, it is fixed and a stubbed test covers it; if it comes from Vision, the comment says so, #175 gets a comment with the differing lines, and no code changes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
The recordings and report from task 2; `Packages/LabelScanning/Sources/LabelScanning/DocumentReader.swift` and `FoundationModelLabelReader.ocrText` for the conditional fix; `gh pr comment`.

## Input Dependencies
Task 2 (the evaluation that writes recordings), task 3 (checked expected values), and the user's run.

## Output Artifacts
- Committed recordings: the baseline for every field in every run.
- The findings comment, which tasks 5 and 8 read: whether a clipped-name rule is needed, and the list of known misses.

## Implementation Notes
<details>

The three assumptions (plan section "The First Run Decides"):

1. **OCR states the missed rows.** The six nutrient misses in #175 are Doritos cholesterol, sodium, potassium and calcium, Just Soup energy, and Old El Paso trans fat. For each, find the OCR line in the panel's table rows (or transcript). "Clear" means one nutrient name directly followed by one amount in a fitting unit. Count the clear ones. Fewer than 4: apply the stop rule.
2. **A clipped row name.** Look for OCR rows whose name lost its first letter (for example "odium 170 mg"). Say yes or no, and list the rows. Task 5 adds the narrow rule only if the answer is yes.
3. **Doritos' OCR differing between runs.** Compare the three runs' front and panel text. If the same lines appear in a different order, or a different 10 lines reach the prompt (`prominentLines` is sorted by box height in `DocumentReader` and cut to 10 in `FoundationModelLabelReader.ocrText`), the cause is in app code: make the order deterministic (for example break height ties by position, then text) and add a stubbed test. If the recognised text itself differs, it is Vision: change nothing.

Also:
- The first run should match #175's report apart from run-to-run OCR differences, because the code under test is unchanged. If it doesn't (for example a newer macOS), say so in the comment: the recordings, not #175's report, are the baseline from here on.
- Only the user's Mac can run the evaluation. Vision OCR and Apple Intelligence don't work on CI or the Mac VMs.
- Do not start the cross-check, the instruction changes or the replay test in this task.

</details>
