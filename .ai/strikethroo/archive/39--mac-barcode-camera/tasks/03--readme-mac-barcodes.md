---
id: 3
group: "docs"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - technical-writing
complexity_score: 1
execution_profile: "docs-and-config"
---
# README: the Mac barcode camera

## Objective
Update README.md's "Barcodes" section so its "On the Mac" paragraph describes Scan with Camera… and the slots' Take Photo….

## Skills Required
Technical writing in the README's plain, short style.

## Acceptance Criteria
- [ ] `grep -n 'Scan with Camera' README.md` matches the "On the Mac" paragraph in "Barcodes".
- [ ] The paragraph says the camera reads the barcode live from the built-in, USB or Continuity Camera camera, closes by itself, and keeps a photo as the front; that the Front and Nutrition Panel photos have Choose File…, Choose from Photos… and Take Photo…, as in Scan Label; and keeps the existing text about File > New Food from Barcode Photo… (⌥⌘O), drop and paste, Review Scan and Rescan.
- [ ] Denied-access copy in "Mac cameras" still matches the app if it quotes it.

## Technical Requirements
README.md only. No CLAUDE.md change.

## Input Dependencies
Task 2's final button names (Scan with Camera…, Take Photo…).

## Output Artifacts
Updated README.md.

## Implementation Notes
The current paragraph starts "**On the Mac**, barcodes are read from a photo of the product: …". Rewrite it in the same voice; British/Canadian spelling as elsewhere in the README; no marketing tone.
