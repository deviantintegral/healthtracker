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

> **Done (2026-12-07):** built from the user's front and panel photos (supplied after the first pass) as `LabelScanningEvaluation/Fixtures/doritos-nacho-cheese`: cropped with ImageMagick (installed with apt), re-encoded at quality 90, all metadata but the colour profile stripped with exiftool, GPS check empty. The originals weren't committed.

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
