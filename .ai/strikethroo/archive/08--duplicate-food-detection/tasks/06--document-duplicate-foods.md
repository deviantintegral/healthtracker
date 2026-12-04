---
id: 6
group: "documentation"
dependencies: [3, 4]
status: "completed"
created: 2026-12-04
skills:
  - technical-writing
complexity_score: 2
---
# Document duplicate Foods in README and CLAUDE.md

## Objective
Explain the duplicate review and Merge Foods to users and record the conventions for future work.

## Skills Required
technical-writing.

## Acceptance Criteria
- [ ] README.md: a short "Duplicate Foods" note in the label scanning section covering what the review suggests, what Update Existing changes (and that past log entries don't), and how Merge Foods works (⇧⌘M on the Mac), including the sync limitation (an entry logged on another device to a merged-away Food keeps its snapshot but loses its link).
- [ ] CLAUDE.md: one convention line: duplicate matching lives in HealthCore (`DuplicateMatcher`); merging Foods goes only through `Food.merge` (repoint entries, never edit snapshots); the scan review never merges or overwrites without the user's choice.
- [ ] `grep -n "Duplicate" README.md CLAUDE.md` shows both additions.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown.

## Input Dependencies
Tasks 3 and 4 (final names and behaviour).

## Output Artifacts
README.md and CLAUDE.md updates.

## Implementation Notes
<details>
Keep it short and in the README's existing voice. Don't change unrelated sections.
</details>
