---
id: 7
group: "onboarding-docs"
dependencies: [3, 4, 5]
status: "completed"
created: 2026-12-09
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README, CLAUDE.md and UI text glossary

## Objective
Document the welcome and tips for people and agents (plan 62, "Documentation").

## Skills Required
Technical writing.

## Acceptance Criteria
- [x] README gains a "### Welcome and tips" section among the feature sections (near "### Reminders"): what the welcome shows, once per device (existing users once after updating), the optional steps, tips on Today, Log, Foods, Weight and Trends, Turn Off Tips and the Show Tips toggle, Show Welcome and Tips Again in Settings > About and Help, and that it stays on the device (not synced, not in backups).
- [x] CLAUDE.md gains one convention bullet: onboarding rules live in HealthCore's `Onboarding/` (`OnboardingRules`); state is device-local in `UserDefaults` (`PreferenceKey.onboarding`), never synced or in the backup format; tips attach only through `.screenTip`; UI tests skip the welcome and tips unless `-show-welcome YES` / `-show-tips YES`. Check task 4's Help shortcut exception is there.
- [x] `docs/ui-text.md` glossary gains rows for "Tips" (use "Tips", "Turn Off Tips", "Show Welcome and Tips Again"; don't use "tour", "intro" or "onboarding" in the UI) and "Welcome".
- [x] Only these three files change in this task.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown; match each file's tone (README: plain sentences; CLAUDE.md: terse bullets).

## Input Dependencies
Tasks 3–5 for exact names and identifiers.

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Read README's "### Reminders" section and CLAUDE.md's "Reminder rules" bullet for tone. Keep the CLAUDE.md addition short: every agent reads it.
</details>
