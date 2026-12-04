---
id: 6
group: "docs"
dependencies: [5]
status: "completed"
created: 2026-12-04
skills:
  - technical-writing
complexity_score: 2
---
# README and CLAUDE.md for Siri and Shortcuts

## Objective
Document Siri and Shortcuts for users and the HealthIntents conventions for contributors.

## Skills Required
Technical writing.

## Acceptance Criteria
- [x] README has a "Siri and Shortcuts" section: example phrases, what Siri can and can't do (no estimates, no recipes or reference foods, Health weights read-only, no undo for Siri writes), Spotlight indexing and its privacy, the unlocked-device rule and the macOS caveats; the package list names `Packages/HealthIntents`.
- [x] CLAUDE.md has the HealthIntents convention bullet, the `swift test --package-path Packages/HealthIntents` command, and Siri and Shortcuts recorded as an exception to the Mac menu-command rule.
- [x] `grep -n "HealthIntents" README.md CLAUDE.md` shows both.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only. No change to `docs/backup-format.md` (no schema or backup change).

## Input Dependencies
Task 5 (final names and behaviour).

## Output Artifacts
Updated README.md and CLAUDE.md.

## Implementation Notes
<details>
Keep the existing README voice: short sentences, bold lead-ins in lists.
</details>
