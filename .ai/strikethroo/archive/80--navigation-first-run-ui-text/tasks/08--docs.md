---
id: 8
group: "docs"
dependencies: [1, 2, 3, 4, 5, 6, 7]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README, CLAUDE.md and UI text glossary

## Objective
Update the docs for this plan's changes (plan 80, "Documentation").

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README overview: the iOS sentence says every tab has a Settings button.
- [ ] README "Welcome and tips": tips close with their close button; Settings > About > Show Tips turns them all off or back on; no mention of Turn Off Tips.
- [ ] README "Reminders": switches are disabled while notifications are off; the 7-day pause and that opening the app starts them again.
- [ ] README "Health integration": the "No data" footnote (either nothing recorded or reading turned off) and how to stop syncing.
- [ ] README "Backup and export": the Settings row is "Undo Last Restore"; the command stays Restore Previous Data; a file that can't be used offers Choose Another File….
- [ ] `docs/ui-text.md` glossary "Tips" row: "Show Tips" (the welcome's toggle and Settings > About), "Show Welcome and Tips Again"; "Turn Off Tips" removed.
- [ ] CLAUDE.md, under the UI text bullet: shown text uses curly apostrophes, checked by `.github/scripts/check-ui-apostrophes.sh` in the Linux job; exceptions only in its allowlist.
- [ ] `grep -n "Turn Off Tips" README.md docs/ui-text.md CLAUDE.md` prints nothing; `bash .github/scripts/check-ui-apostrophes.sh` still passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown; follow `docs/ui-text.md` for quoted UI text.

## Input Dependencies
Tasks 1 to 7.

## Output Artifacts
Updated README.md, docs/ui-text.md, CLAUDE.md.

## Implementation Notes
<details>
- Keep README edits to the sentences that change; don't restructure sections.
- Use curly apostrophes in quoted UI text.
</details>
