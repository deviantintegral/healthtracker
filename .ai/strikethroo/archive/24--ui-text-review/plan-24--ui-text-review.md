---
id: 24
summary: "Review every piece of user-facing text against a written rule set for UI copy, using a generated inventory of strings, and fix what's unclear"
created: 2026-12-04
---

# Plan: UI Text Review

## Original Work Order

> **Issue #82: Review all UI text for clarity**
>
> (The issue has no body and no comments.)

The orchestrating request scoped it further: "Scope it as a systematic review, with a clear rule set for UI copy and an inventory of strings. Be aware that plans 21 to 23 change some screens."

## Plan Clarifications

The user was not available. These were resolved autonomously, as the batch brief allows. Rows marked **Open — needs user** are product or scope decisions the plan follows with a recommended default. The approval gate was skipped. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| What counts as "UI text"? | Auto-resolved from the code. Everything a person reads or hears from the app: SwiftUI titles, buttons, menu commands, section headers, labels, field prompts, footers, empty states, alerts and confirmations, `.help` tooltips, VoiceOver labels and hints (`HealthTracker/`); the permission prompts (`NSCameraUsageDescription` in `project.yml`, the two Health usage strings in `HealthTracker/Info.plist`); Siri and Shortcuts text (intent titles, parameter prompts, dialogs, entity names and `AppEnums` in `Packages/HealthIntents`, App Shortcut phrases and short titles in `HealthTracker/Siri/HealthShortcuts.swift`, spoken answers in HealthCore's `Siri/SiriAnswers.swift`); and display text built in HealthCore that the app shows, such as label-check messages (`LabelScanning/LabelChecks.swift`) and nutrient names (`Nutrition/Nutrient.swift`). |
| What's out of scope? | Assumption: reference food names and attributions (published data from CNF, USDA and CoFID), `Credits.rtf` (licence text), sample data used only by UI tests (`UITestSeed*`) and stub-only buttons (for example "Use Sample Photos"), log messages, README and `docs/`, and accessibility identifiers. These aren't app copy, or their wording isn't ours to change. |
| Can stored or exported text change? | Auto-resolved: no. Enum raw values (for example `MealType`), `UserDefaults` keys, backup file names, CSV headers and JSON keys (`docs/backup-format.md`) are data, not copy. Changing them breaks restores of older backups and iCloud data. Only the displayed text changes. No SwiftData or backup format change, so there's nothing to keep compatible. |
| How does this fit with plans 21 to 23, which change some screens? | **User** (2026-12-04): chose the recommended default: run this plan after plans 21 (inspector pane), 22 (Today summary and logging) and 23 (Add Food dialog) merge. The inventory is generated from `main` when execution starts, so their new and changed strings are reviewed as they stand. Plans that land after this one follow the rule set instead of being reviewed here. Since plan 21 was split, "plans 21 to 23" here includes its parts, plans 29 to 31. |
| Where do the rules live? | Assumption: a short `docs/ui-text.md` (rules and glossary), with one line in CLAUDE.md's Conventions pointing to it. Without that, the next plan adds text that breaks the rules again. |
| Is the inventory kept? | **User** (2026-12-04): chose the recommended default: the inventory is a working file in this plan's folder (`ui-text-inventory.md`), and the small script that produces it is committed under `scripts/` so the inventory can be regenerated when plans 21 to 23 land before execution, and for later reviews. No CI gate: a lint for copy would flag too many false positives to be worth it now. |
| Which spelling? | Auto-resolved: Canadian English. The app already says "Favourites", "millilitres (ml)" and "Calories (kcal)", and the bundle ID is `ca.furrypaws.healthtracker`. |
| "Calories" or "Energy"? | **User** (2026-12-04): chose the recommended default: both, with fixed meanings. "Calories" is the everyday word for the day's budget and totals (Today's "Calories" section, Trends' "Calories" card, Siri's "Calories Left", and issue #88's "Calories Remaining"). "Energy" is the nutrient row on a food or amount, where the unit may be kJ (`EntryForm`'s "Energy" row, `RecipeEditor`, Settings' "Energy" unit picker). "Active Energy" stays, because it's Apple Health's name. |
| May the review change layout or behaviour? | Assumption: no. It changes words only. A problem that needs a new control or a different screen (for example an empty state with no way forward) is filed as a GitHub issue, not fixed here. |
| Are Siri invocation phrases changed? | Assumption: no, unless one is wrong. They shipped in plan 13 (#65), and people learn them. Titles, prompts, dialogs and spoken answers are reviewed like any other text. |
| Is localisation (a String Catalog, translations) in scope? | Assumption: no. Strings already go through `String(localized:)` or `LocalizedStringKey`. The review keeps that, and fixes any string that is concatenated from fragments, which a translator couldn't handle later. |
| How is it verified, given the VM can't build the app? | Auto-resolved from CLAUDE.md: `swift test` in `Packages/HealthCore` (Siri answer and label-check tests pin some wording), and CI's iOS and macOS UI tests and `ui-media` screenshots for the app. |

## Executive Summary

The app's text has grown plan by plan. It mostly follows the same habits (Canadian spelling, title case on buttons, "…" on commands that open a form), but nothing writes those habits down. Some text uses internal terms (for example "Reference Foods" next to empty states that say "common foods"), some Settings footers are long explanations, and the same idea is sometimes named two ways ("Delete" and "Remove", "Calories" and "Energy").

This plan does a systematic review. First it writes the rules for UI text and a glossary in `docs/ui-text.md`. Then it generates an inventory of every user-facing string, from the app, the Siri intents, the permission prompts and the text HealthCore builds. Each string is checked against the rules and marked keep or change, with the new wording and the rule it broke. Finally the changes are applied, tests that match on text are updated, and screenshots show the changed screens on iOS and macOS.

The review changes words, not behaviour or stored data. It runs after plans 21 to 23 and 29 to 31, which add and change screens, so their text is reviewed too. Later plans follow the written rules.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No written rules for UI text. | `docs/ui-text.md` holds the rules and a glossary, and CLAUDE.md points to it. | Clear text stays clear only if the next change follows the same rules. |
| No list of the app's strings. | An inventory of every user-facing string, with location, kind, verdict, new text and the rule applied. | A systematic review needs a complete list, and the reviewer of the PR can see what changed and why. |
| Some concepts have two names (Delete/Remove, Calories/Energy, Reference Foods/common foods). | One name per concept, as the glossary says. | Two names make people wonder if there are two things. |
| Some descriptions and footers explain internals or run long. | Descriptions say what happens and what to do next, briefly. | Issue #82: clarity. |
| Siri answers are checked by HealthCore tests. | They follow the same rules, read naturally aloud, and the tests match the new wording. | Siri is UI too. |

### Background

- About 270 user-facing string literals in `HealthTracker/` (a rough count of SwiftUI text calls). The most are in `Foods/RecipeEditor.swift`, `Log/LogView.swift`, `Foods/FoodsView.swift`, `Foods/ReferenceFoods.swift` and `Foods/FoodForm.swift`. Plus `Packages/HealthIntents` (intent titles, dialogs, entity names, `AppEnums.swift`), HealthCore's `SiriAnswers.swift`, and the three permission strings.
- Existing habits the rules start from: title case for buttons, menu items and titles ("Log Meal Again Today", "Merge Foods…"); "…" (U+2026) on commands that open a form ("Edit Meal…", "Choose Files…"); sentence case with full stops in descriptions; Canadian spelling.
- Platform-specific text already exists. `HealthSettingsSection` has a Mac-only footer and iOS instructions ("open the Health app, tap your profile…"). Platform words belong only in platform branches.
- UI tests mostly find elements by accessibility identifier, but some match by visible label (for example `select(section:title:)` with "Today", "Log"; `pressToolbarButton(_:label:in:)`). HealthCore's `SiriAnswersTests` and `LabelCheckTests` assert exact wording.
- Plans 12 (PR #67, reminders), 15 to 23 and 25 to 28 are being planned or built in parallel. Several add text: settings rows, inspector panes, a Today summary, Add Food empty states, a Fresh Start confirmation, a developer option.

## Architectural Approach

```mermaid
flowchart LR
    R[Rules and glossary<br/>docs/ui-text.md] --> V[Review each string]
    S[scripts/ui-strings<br/>extract from main] --> I[Inventory<br/>ui-text-inventory.md]
    I --> V
    V --> C[Apply changes<br/>app, HealthIntents, HealthCore, plists]
    C --> T[Update tests that match text]
    T --> E[swift test + CI UI tests + screenshots]
    V -- needs a UI change --> G[GitHub issue, not fixed here]
```

### Rule set and glossary

**Objective**: Write down what clear text means for this app, so the review is consistent and later plans can follow it.

`docs/ui-text.md` is short. It holds these rules, each with one good and one bad example from the app:

1. **Say what it does.** Buttons and menu items are a verb and an object ("Scan Label", "Delete Meal"), never "OK", "Submit" or "Yes".
2. **Case.** Title case for titles, buttons, menu items, section headers, picker and toggle labels. Sentence case, with a full stop, for descriptions, footers and alert messages.
3. **Ellipsis.** "…" (one character) only when the command opens something that needs more input before it acts. Never "...".
4. **One name per concept.** Use the glossary's term everywhere, including Siri.
5. **Canadian English.** "Favourites", "millilitres", "colour".
6. **Plain words.** No internal terms (store, snapshot, sync coordinator, catalogue, model, payload), no raw enum or error text.
7. **Short.** A description is one or two sentences: what happens, then what to do. Detail that most people don't need goes, or moves to a footer.
8. **Next step.** Empty, error and permission-denied states say what's wrong and what to do about it, without blame.
9. **Destructive actions name what's lost.** A confirmation's button repeats the action ("Delete 3 Foods").
10. **Device-neutral in shared code.** "Choose" or "select" rather than "tap" or "click". Platform words only in `#if os(...)` branches.
11. **Numbers and units come from formatters** and the user's unit settings, not typed into prose.
12. **VoiceOver.** Every icon-only control has a label. Labels don't repeat the role ("button") or the visible text.
13. **Siri reads it aloud.** Spoken text has no symbols or abbreviations a voice would stumble on, and reads as a sentence.
14. **Localisable.** Whole sentences through `String(localized:)` or `LocalizedStringKey`, with interpolation, never fragments joined together.

The glossary lists one term for each concept that has two names today. It starts with Calories and Energy (see Plan Clarifications), Delete and Remove (Delete removes data, Remove takes something out of a list without deleting it, such as an ingredient), and Reference Foods and "common foods" (one term, chosen during the review from the one already in the most prominent label). Other terms are added as the review finds them.

### String inventory

**Objective**: A complete, checkable list of every user-facing string.

- A small, dependency-free script under `scripts/` (shell or Python standard library, so it runs on Linux) lists candidate strings with file and line from the sources named in Plan Clarifications. It's a grep over known call shapes, so it over-collects. The reviewer drops non-copy rows (identifiers, format strings) by hand. It doesn't need to be perfect, only complete.
- Its output goes into `.ai/strikethroo/plans/24--ui-text-review/ui-text-inventory.md`, grouped by screen or area (Log, Add Food, Today, Foods, Recipes, Scanning, Trends, Weight, Settings, Backup, menus, Siri, permissions). Columns: location, kind (title, button, menu, header, description, empty state, alert, help, VoiceOver, Siri, permission), current text, verdict (keep or change), new text, rule.
- Strings built at run time (interpolation, `switch` over an enum) are listed once with their pattern.
- The inventory is regenerated from `main` at the start of execution, after plans 21 to 23 and 29 to 31.

### Review and apply

**Objective**: Every string checked, every change applied in one consistent pass.

- Every inventory row gets a verdict. "Keep" needs no reason. "Change" names the rule.
- Changes stay in the text. Problems needing a UI change become GitHub issues, listed in the inventory and the PR.
- Persisted values, identifiers and Siri invocation phrases stay unchanged (see Plan Clarifications).
- Tests that match on wording are updated with the text: UI tests that use labels, `SiriAnswersTests`, `LabelCheckTests`, and any other HealthCore test that asserts text.

### Evidence

**Objective**: Show the changed text on the real screens.

- Every screen with changed text needs a screenshot on iOS and macOS. Most already come from existing UI tests' `attachScreenshot` calls. Where a screen with changed text has none, add an `attachScreenshot` to an existing test that already reaches it, with realistic seeded data.
- The PR has a table of the most visible changes (before and after) and links the inventory for the rest.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Renaming breaks UI tests that match on labels**: `select(section:title:)` and `pressToolbarButton(_:label:in:)` find some elements by text.
    - **Mitigation**: Grep `HealthTrackerUITests/` for each changed string before changing it, and update the test in the same commit.
- **Changing stored strings breaks data**: some displayed text may come from a raw value.
    - **Mitigation**: Change display mappings only. Raw values, keys, CSV headers and backup names stay (see Plan Clarifications). `swift test` covers backup round trips.
- **Siri phrase changes break shortcuts people use**.
    - **Mitigation**: Invocation phrases stay unless one is wrong, and any change is called out in the PR.
</details>

<details>
<summary>Implementation Risks</summary>

- **Conflicts with plans changing the same views**: plans 12, 15 to 23 and 25 to 28 edit many of the same files.
    - **Mitigation**: Run after 21 to 23 and 29 to 31 merge, regenerate the inventory from `main`, and keep the change to string literals so rebases are small. Plans merged later follow `docs/ui-text.md`.
- **Scope creep into redesign**: clarity problems often look like layout problems.
    - **Mitigation**: Words only. Everything else becomes an issue.
- **A huge, hard-to-review diff**.
    - **Mitigation**: Commits grouped by area, and the inventory says why each string changed. The PR stays one plan, as CLAUDE.md asks.
- **Taste disagreements**: wording is subjective.
    - **Mitigation**: Every change cites a written rule. The user reviews the rules and glossary in the PR, and can veto a rule, which reverts its changes.
</details>

## Success Criteria

### Primary Success Criteria

1. `docs/ui-text.md` exists with the rules and glossary, and CLAUDE.md links to it.
2. The inventory covers every source listed in Plan Clarifications, and every row has a verdict. Every "change" names a rule.
3. The changes are applied: no "..." in UI text, no two names for a glossary concept, no non-Canadian spelling, and every icon-only control has a VoiceOver label.
4. No persisted value, accessibility identifier, backup header or Siri invocation phrase changed (checked by diff review).
5. `swift test` in `Packages/HealthCore` passes, and CI's iOS and macOS UI tests pass.
6. Screenshots of every screen with changed text, on iOS and macOS, are in the PR, meeting the Demo Readiness checklist in `POST_EXECUTION.md`.
7. Problems that need a UI change are filed as GitHub issues and listed in the PR.

## Self Validation

1. Re-run the inventory script on the final branch and confirm every row in the new output is in the inventory with a verdict, so nothing was added or missed since the review.
2. Grep the app, HealthIntents and HealthCore sources for `"...`, for US spellings in user-facing text (for example `Favorite"`, `Color`, `Center`) and for each glossary term's rejected alternative. Confirm no hits in UI text.
3. Diff `git diff origin/main -- '*.swift'` for changes to raw values, `accessibilityIdentifier`, `UserDefaults` keys, backup headers and `HealthShortcuts` phrases, and confirm there are none (or each is called out).
4. Run `swift test` in `Packages/HealthCore` and confirm it passes.
5. Push, wait for CI, download `ui-media` with `gh run download <run-id> -n ui-media`, and look at each screen with changed text on both platforms. Confirm the new text shows, nothing is truncated or overlapping, and the Demo Readiness list holds (light and dark, larger Dynamic Type on iOS).
6. Read the Siri answers in `SiriAnswersTests` aloud (or with `say` on the Mac VM) and confirm they sound natural.
7. Embed the screenshots per "Pull Request UI Evidence" in `POST_EXECUTION.md`, and check every image URL returns HTTP 200. List anything not verifiable in CI (iPad layout, Siri on a device) as unverified.

## Documentation

- New: `docs/ui-text.md`, the rules and glossary.
- CLAUDE.md: one line under Conventions: follow `docs/ui-text.md` for any user-facing text.
- README: no change.

## Resource Requirements

### Development Skills

- UX writing, and Apple's Human Interface Guidelines for text on iOS and macOS.
- SwiftUI and App Intents, to find where text is built and which values are stored.
- XCUITest, to update tests that match on text and to add screenshots.

### Technical Infrastructure

- `swift test` on Linux for HealthCore.
- CI for the app build, UI tests and `ui-media` screenshots. The Linux VM can't build the app.
- Optional: the `utm-mac-1` Mac VM for a quick look while CI queues.

## Integration Strategy

The review lands as one PR after plans 21 to 23 and 29 to 31. From then on, `docs/ui-text.md` is part of the conventions every plan follows, so new text doesn't need another full review.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 21 (inspector pane: shared inspector and Log), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
  - plan 22 (Today summary and logging), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
  - plan 23 (Add Food dialog), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
  - plan 29 (Today inspector), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
  - plan 30 (Trends inspector), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
  - plan 31 (Foods and Weight inspectors), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 16 (settings sync): New settings text: reviewed by plan 24 if it lands first, otherwise it follows `docs/ui-text.md`.
  - plan 25 (generated demo data): New developer option text: reviewed by plan 24 if it lands first, otherwise it follows `docs/ui-text.md`.
  - plan 26 (Fresh Start reset): The Fresh Start sheet's text: reviewed by plan 24 if it lands first, otherwise it follows `docs/ui-text.md`.
- **Plan 12 (logging reminders, PR #67, in progress):** no required order; its reminder text is reviewed if it lands first.

- **Plans 21, 29, 30 and 31 (inspector pane, split from one plan; #85, #87, #92)**: add inspector panes on Mac and iPad with new labels and empty states. Review after they land.
- **Plan 22 (today-summary-logging, #88, #84)**: changes Today's top section ("Calories Remaining", "Active Energy") and adds logging from Today. Its wording is the reason for the Calories/Energy glossary row. Review after it lands.
- **Plan 23 (add-food-dialog, #86)**: moves Scan Label and adds Add Food empty-state actions and text. Review after it lands.
- **Plan 12 (PR #67, reminders)** adds a Reminders settings section and notification text. If it merges first it's reviewed here. If not, it follows the rules.
- **Plans 16, 25, 26** add settings rows, a developer option and a Fresh Start confirmation. Same rule: reviewed if merged first, otherwise they follow the rules.
- Out of scope: translations or a String Catalog, App Store text, README and `docs/` prose, redesigning screens.

### Change Log

- 2026-12-04: Plan created from issue #82 and the orchestrator's scoping (systematic review, rule set, inventory, awareness of plans 21 to 23), with autonomous clarification (user not available; approval gate skipped). Three rows are **Open — needs user**: ordering after plans 21 to 23, keeping the inventory script, and the Calories/Energy split.
- 2026-12-04: Refined autonomously. Added Siri, permission strings and HealthCore display text to the scope; stated that raw values, identifiers, backup headers and Siri invocation phrases stay; added the risk of UI tests matching on labels; made "words only, file issues for the rest" explicit; added the re-run check that the inventory is complete.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged.
- 2026-12-04: Plan 21 was split into plans 21, 29, 30 and 31 (PR #126); references to plan 21 now point at the plan that holds that work.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Task Dependencies

```mermaid
graph TD
    001[Task 001: Rules and glossary] --> 003[Task 003: Review logging and food screens]
    002[Task 002: Inventory script] --> 003
    001 --> 004[Task 004: Review settings, trends, menus, Siri, HealthCore]
    002 --> 004
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Rules and inventory
**Parallel Tasks:**
- ✔️ Task 001: Write the UI text rules and glossary
- ✔️ Task 002: Write the UI string inventory script and generate the inventory

### ✅ Phase 2: Review and apply
**Parallel Tasks:**
- ✔️ Task 003: Review and apply text changes: logging and food screens (depends on: 001, 002)
- ✔️ Task 004: Review and apply text changes: settings, trends, menus, Siri and HealthCore text (depends on: 001, 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
- `docs/ui-text.md` holds the 14 rules and the glossary (Calories/Energy, Delete/Remove, Reference Foods, My Foods, Log/Add, logged food, Food, Weight, Apple Health). CLAUDE.md points to it.
- `scripts/ui-strings.py` (Python standard library) generates the inventory. `ui-text-inventory.md` in this folder has 1,215 rows, every one with a verdict: 1,104 keep, 37 change, 74 drop (one row can hold several strings).
- Changes are words only: one name per concept ("Reference Foods" instead of "common foods", "logged foods" instead of "log entries"/"food entries", "Apple Health" instead of a bare "Health", "Calories" on the Calories chart's lines), the Sample Data message as one localized sentence (rule 14), shorter Apple Health footers, "Choose from Photos…" for the Photos picker, and shorter or clearer messages in Recipes and Scanning.
- Four problems that need more than words were filed: #208 (fragment sentence in recipe import), #209 (raw system error text), #210 (long scanning instructions), #211 (kcal typed into a label-check message and Siri's spoken unit).

### Noteworthy Events
- Review gate result, verbatim:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The shell command that writes it was stopped at a permission check: Claude Code asks before any shell command creates or changes a file in the workspace, and it wasn't approved here.\n\nThis is the command I ran:\n\n```bash\nprintf 'strikethroo-readiness:7a341ab2-85d3-4575-8bca-9ada811ef24f\\n' > strikethroo-readiness.txt\n```\n\nTo finish, either approve shell file writes in this workspace and I'll run it again, or run it yourself. I didn't try another way to write the file, because that would just get around the same check. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The shell command that writes it was stopped at a permission check: Claude Code asks before any shell command creates or changes a file in the workspace, and it wasn't approved here. This is the command I ran: ```bash printf 'strikethroo-readiness:7a341ab2-85d3-4575-8bca-9ada811ef24f\\n' > strikethroo-readiness.txt ``` To finish, either approve shell file writes in this workspace and I'll run it again, or run it yourself. I didn't try another way to write the file, because that would just get around the same check. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Since the gate skipped, an independent review subagent reviewed `git diff origin/main...HEAD`. It found no bugs. Acted on: the Mac Apple Health footer without iCloud had lost its next step and an unclear "it" (restored); "its weights" in the iCloud footer read as if every weight came from Apple Health (now "the weights and Active Energy it reads"); the merge sheet's doc comments quoted the old text (updated); a dangling "first" in the recipe loop message (dropped); "adds it to your foods" in the Reference Foods footer (now "My Foods"). Ignored: mapping `EntryForm` to an Add Food area in the script (the inventory notes where Add Food strings live, and moving rows adds churn), and a `BrokenPipeError` when the script's output is cut short (harmless).
- The orchestrator reverted task 4's "OK" → "Dismiss" on two informational alerts and refined rule 1 instead: Apple's guidelines allow "OK" to acknowledge an alert that only informs, and the change would have touched two UI tests for no clarity gain.
- The orchestrator reworded the recipe loop message ("Remove that recipe from this recipe's ingredients") so it says which recipe to edit, and shortened the scan message when Apply isn't available (rule 7).
- Plans 38 (#204) and 39 (#188) merged into `main` during the review. After merging `origin/main`, their 23 new strings were reviewed in an addendum to the inventory: two accessibility hints gained a full stop, and the Scan with Camera… button lost an accessibility label that replaced its visible title (rule 12).
- Mac VM: `build` (macOS and iPhone, no warnings) and `BackupUITests` + `DeveloperSettingsUITests` on macOS (7 tests) and those plus `HealthUITests` on iOS (10 tests) passed. After the merge, `build` again (no warnings) and `BarcodeTests` on macOS (14 tests) passed. `swift test` in HealthCore passed (no HealthCore text changed).

### Necessary follow-ups
- Issues #208, #209, #210 and #211.
- Decide whether the glossary allows "product" for a scanned package (scanning screens use it; left unchanged).
- Plans 38, 39 and 40 (open PRs) follow `docs/ui-text.md` instead of being reviewed here.
