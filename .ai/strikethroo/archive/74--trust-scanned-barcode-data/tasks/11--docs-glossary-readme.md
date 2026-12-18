---
id: 11
group: "docs"
dependencies: [3, 4, 5, 6, 7, 8, 9]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Glossary, README and CLAUDE.md

## Objective
Document plan 74's words and behaviour ("Documentation").

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] `docs/ui-text.md` glossary has rows for Scan Food, Product Found, No Barcode, Save and Check Label, Check Label (the review) and label check ("Label check: …"), Apply Scanned Label, Keep Saved Values, To Review.
- [ ] README "Barcodes" describes the found step's nutrition and editable, re-cased name, Use Existing, Add Barcode…, the new Check Label buttons and large-change flag, matching checks clearing by themselves, and the badge; no "Skip"/"Check Label button"/"Dismiss" wording for the old controls remains. README "Label scanning" mentions values to check and the photo step moving on by itself.
- [ ] CLAUDE.md's Barcodes bullet adds: bundled product names are re-cased only through HealthCore's `ProductNameCasing` (values untouched), and matching label checks are cleared only by the runner through `PendingScan.clearIfLabelMatches`.
- [ ] `grep -n "Skip\*\*\|\*\*Dismiss\*\*" README.md` shows no stale Barcodes wording.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Plain, Canadian English, following the existing README voice.

## Input Dependencies
Tasks 3–9 (final strings).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Read the final strings from the code (`grep -rn '"Product Found"\|"No Barcode"\|"Keep Saved Values"' HealthTracker`) rather than from the plan, in case a task adjusted them.
</details>
