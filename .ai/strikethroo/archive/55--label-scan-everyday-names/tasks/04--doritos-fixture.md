---
id: 4
group: "fixtures"
dependencies: [3]
status: "completed"
created: 2026-12-07
skills:
  - documentation
complexity_score: 3
execution_profile: "docs-and-config"
---
# Doritos-style fixture from the user's photos

> **Skipped (2026-12-07): photos not yet supplied.** The user's front and panel photos weren't available when this task ran, and photos are never invented, generated or downloaded. The Doritos case is unmeasured; PR #254 says so. Adding the fixture later is a follow-up: process the user's photos per the fixtures README and name it with the everyday name.

## Objective
Add a fifth fixture from the user's front and panel photos of a Doritos-style product, processed per the fixtures README.

## Skills Required
Image processing (exiftool) and fixture data entry.

## Acceptance Criteria
- [ ] Only the user's photos are used; never invent, generate or download photos. If none are supplied, skip and mark the case "unmeasured — photos not yet supplied" in the plan and the PR.
- [ ] Photos cropped, resized, re-encoded, metadata stripped; the GPS check prints nothing.
- [ ] `expected.json` uses the everyday name ("Doritos Nacho Cheese" style), brand and values as printed, `status: draft`.
- [ ] Verification: `exiftool -r -if '$gps:all' -p '$Directory/$FileName' LabelScanningEvaluation/Fixtures` prints nothing; LabelScanning fixture tests pass.

## Technical Requirements
`LabelScanningEvaluation/Fixtures/<product>/`.

## Input Dependencies
The user's photos (external dependency); task 3's README step 6.

## Output Artifacts
New fixture.

## Implementation Notes
<details>
Follow `LabelScanningEvaluation/Fixtures/README.md` steps 1–7 exactly.
</details>
