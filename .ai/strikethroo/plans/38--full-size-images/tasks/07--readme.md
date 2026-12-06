---
id: 7
group: "docs"
dependencies: [5]
status: "completed"
created: 2026-12-06
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README updates

## Objective
Document the kept photos and the viewer in README.md.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] Label scanning and Foods sections: a saved food keeps its front and nutrition panel photos (1024 px); "Show Photo(s)" (on the Mac also File > Quick Look Photo, ⌘Y, or Space) opens them in Quick Look, as does tapping a photo while reviewing a scan.
- [ ] Schema version references become `SchemaV12` (lines ~134 and ~170), the data model mentions `panelPhotoData`, and the iCloud cross-device check includes the panel.
- [ ] Verification: `grep -n "SchemaV11" README.md` prints nothing.

## Technical Requirements
Match the README's existing voice (short, plain sentences).

## Input Dependencies
Task 5's final names.

## Output Artifacts
README.md changes.

## Implementation Notes
<details>
- Commit as `docs: …` with the brief's trailers.
</details>
