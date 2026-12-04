---
id: 11
group: "documentation"
dependencies: [7, 8, 10]
status: "completed"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 2
---
# Document label scanning in README and CLAUDE.md

## Objective
Add the README "Label scanning" section and the CLAUDE.md conventions the plan lists.

## Skills Required
technical-writing.

## Acceptance Criteria
- [x] README "Label scanning": how it works (on-device Vision OCR plus Foundation Models, no barcodes), privacy (photos stay on the device; the panel photo is discarded), requirements (Apple Intelligence on), the `HEALTHTRACKER_PCC` build flag, the Mac input methods, adding fixtures, and running the evaluation, stating that device accuracy has not been measured yet.
- [x] CLAUDE.md: scanning code lives in LabelScanning and its rules in HealthCore; never auto-save AI output; no barcode/UPC features; no network in the pipeline unless a flagged model tier is chosen; model tiers are added through the `LanguageModel` protocol only; LabelScanning tests run in CI's macOS job.
- [x] `grep -n "Label scanning" README.md` finds the section.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown, matching the existing README tone.

## Input Dependencies
Tasks 7, 8 and 10.

## Output Artifacts
Updated README.md and CLAUDE.md.

## Implementation Notes
<details>
- The thumbnail line ("only the front thumbnail is kept and synced") is added by task 12, once the thumbnail exists.
</details>
