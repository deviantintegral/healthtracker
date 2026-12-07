---
id: 2
group: "inventory"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - python
complexity_score: 4
execution_profile: "standard-implementation"
---
# Write the UI string inventory script and generate the inventory

## Objective
Add a dependency-free script `scripts/ui-strings.py` (Python 3 standard library only, runs on Linux) that lists candidate user-facing strings with file and line, grouped by area, and use it to write `.ai/strikethroo/plans/24--ui-text-review/ui-text-inventory.md` with empty verdict columns.

## Skills Required
python (regex text extraction).

## Acceptance Criteria
- [ ] `python3 scripts/ui-strings.py` runs with no arguments from the repository root on Linux, exits 0 and prints a Markdown inventory to stdout (an optional `--output PATH` writes to a file).
- [ ] Output has one `##` section per area: Log, Add Food, Today, Foods, Recipes, Scanning, Recipe Import, Inspector, Trends, Weight, Settings, Backup, Reminders, Menus and App, Watch, Siri and Shortcuts, HealthCore display text, Permissions. Area comes from the file's folder (a mapping table in the script). Each section is a table: `Location | Kind | Current text | Verdict | New text | Rule`, with Verdict/New text/Rule empty.
- [ ] Sources covered: `HealthTracker/**/*.swift` (excluding `UITestSeed*.swift` and `RecipeImportSamples.swift` if that file is only sample data — check), `HealthTrackerWatch/**/*.swift`, `Packages/HealthIntents/Sources/**/*.swift`, `Packages/LabelScanning/Sources/**/*.swift` (only strings shown to the user, not model prompts — mark prompts out of scope by skipping files/lines clearly marked as instructions to the model), HealthCore display text (`Siri/SiriAnswers.swift`, `LabelScanning/LabelChecks.swift`, `Nutrition/Nutrient.swift`, `Reminders/*`, `Watch/*`, and any other HealthCore file with `String(localized:` or user-visible sentences), `project.yml`'s `NS*UsageDescription`, and `HealthTracker/Info.plist`'s usage descriptions.
- [ ] Extraction is a grep over known call shapes; it over-collects rather than misses. Call shapes at least: `Text(`, `Button(`, `Label(`, `Section(`, `Toggle(`, `Picker(`, `TextField(`, `SecureField(`, `Stepper(`, `Menu(`, `LabeledContent(`, `navigationTitle(`, `.help(`, `.accessibilityLabel(`, `.accessibilityHint(`, `.alert(`, `.confirmationDialog(`, `ContentUnavailableView(`, `String(localized:`, `LocalizedStringResource(`, `LocalizedStringKey(`, `title:`, `message:`, `prompt:`, `dialog:`/`IntentDialog(`, `DisplayRepresentation(`, `TypeDisplayRepresentation(`, `CaseDisplayRepresentation`/case display dictionary literals, `shortTitle:`, `phrases:`, plus any string literal in a `return "…"` / `case … : "…"` line in the HealthCore files listed above. Kind is guessed from the call shape (title, button, menu, header, description, empty state, alert, help, VoiceOver, Siri, permission, other).
- [ ] Lines that contain `accessibilityIdentifier`, `UserDefaults`, `forKey:`, `#Preview`, `Logger`/`logger.`, `print(`, `fatalError(`, `systemImage:`-only literals (SF Symbol names), and `rawValue` are skipped or have only their non-identifier literals listed. Multiple literals on one line become one row (joined with " / ").
- [ ] Verification: `python3 scripts/ui-strings.py | grep -c '^|'` prints a number in the hundreds, and spot checks find known strings: `python3 scripts/ui-strings.py | grep -c 'Merge Foods'` ≥ 1, `| grep -c 'NSCameraUsageDescription\|photograph food packaging'` ≥ 1, `| grep -c 'Calories Left\|calories left'` ≥ 1.
- [ ] The generated inventory file is written to `.ai/strikethroo/plans/24--ui-text-review/ui-text-inventory.md` with a short header: how it was generated (`python3 scripts/ui-strings.py --output …`), the commit it was generated from, and the column legend.

## Technical Requirements
Python 3 standard library only (`re`, `pathlib`, `argparse`, `subprocess` for `git rev-parse` optional). No third-party packages. Executable bit set and a `#!/usr/bin/env python3` shebang. Deterministic sort (area order fixed, then path, then line). Escape `|` in cell text.

## Input Dependencies
None.

## Output Artifacts
`scripts/ui-strings.py`; `.ai/strikethroo/plans/24--ui-text-review/ui-text-inventory.md` (empty verdict columns). Tasks 3 and 4 fill in verdicts.

## Implementation Notes
<details>
- No unit tests for this script: it's a one-off grep helper whose output is checked by eye and by the spot checks above (test philosophy: don't test obvious functionality that breaks visibly).
- Handle multi-line string literals (`"""`) by listing the opening line with the first content line; it's fine to be approximate.
- Handle Swift string interpolation `\(…)` by keeping it verbatim in the cell (it shows the pattern).
- Strings built at run time (switch over an enum) appear as their individual literals; that's fine.
- Area mapping by path prefix, e.g. `HealthTracker/Log/` → Log; `HealthTracker/Foods/RecipeEditor*`, `Recipe*` → Recipes; other `HealthTracker/Foods/` → Foods; `HealthTracker/Foods/AddFood*` or files whose name contains `AddFood` → Add Food; `HealthTracker/Scanning/` → Scanning; `HealthTracker/RecipeImport/` → Recipe Import; `HealthTracker/Inspector/` → Inspector; `HealthTracker/Today/` → Today; `HealthTracker/Trends/` → Trends; `HealthTracker/Weight/` → Weight; `HealthTracker/Settings/`, `HealthTracker/Health/` → Settings; `HealthTracker/Backup/` → Backup; `HealthTracker/Reminders/` → Reminders; `HealthTracker/App/`, `Sections/`, `Shared/` → Menus and App; `HealthTracker/Watch/`, `HealthTrackerWatch/` → Watch; `HealthTracker/Siri/`, `Packages/HealthIntents/` → Siri and Shortcuts; `Packages/HealthCore/` → HealthCore display text, except `Siri/` → Siri and Shortcuts; `Packages/LabelScanning/` → Scanning; plists → Permissions. Check `ls HealthTracker/*/` for the actual file names first and adjust.
- Run it, read a sample of the output, tune the skips so identifiers and SF Symbol names mostly drop out, but don't spend long chasing perfection: the reviewer drops leftover non-copy rows by hand.
- Do not commit; the orchestrator commits per phase.
</details>
