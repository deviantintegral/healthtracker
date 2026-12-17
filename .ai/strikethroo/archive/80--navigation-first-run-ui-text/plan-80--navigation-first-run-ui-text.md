---
id: 80
summary: "Put the Settings gear on every iPhone tab, quiet the screen tips (no Turn Off Tips; a Show Tips switch in Settings), enlarge small hit targets, make apostrophes curly with a CI check, and fix a set of Settings, alert and Fresh Start text and layout issues from the UX review"
created: 2026-12-16
---

# Plan: Navigation, First Run and UI Text

## Original Work Order

> Write Strikethroo plan 80, "Navigation, first run and UI text", from findings D4, D6, D7, D14, D15, D17, D21 (findings-D-crosscutting.md) and C18, C19, C20, C21, C22 (findings-C-progress.md). Coordinator: Settings gear on all five iPhone tabs in the same position; tips drop "Turn Off Tips" (close button + Settings control); enlarge small hit targets; curly apostrophes everywhere plus a grep check in CI or a test (ui-text.md rule); only the two file alerts get a next-step button; Fresh Start's destructive button out of the Save position; Health "No data" explains denied vs none; reminders look disabled when notifications are denied; drop repeated Settings section headers; C22 rename the row label only. Wording changes touching "New Weight Entry"/"Log Weight" belong to plan 77 — avoid overlap.

The findings, as the 2026-12-16 UX review wrote them (paraphrased; screenshots are in the coordinator's `ux-review/ui-media/`):

- **D4**: Settings is reachable only from a gear on the Today tab.
- **D6 / C18**: every screen tip's one action, styled prominent, is "Turn Off Tips". C18 also notes Today's "Connect Apple Health" wraps in a half-width column.
- **D7**: icon-only controls draw at glyph size: the Log's previous/next day chevrons, the favourite star in Add Food rows, Today's "+", the Log Again banner's dismiss "x".
- **D14**: about 80 UI strings use a straight apostrophe and about 40 a curly one.
- **D15**: six alerts end in "OK"; two file alerts could offer the next step.
- **D17**: Settings section headers repeat the pane title; "Reminders" hyphenates at large text.
- **D21 / C22**: Fresh Start's "Erase All Data" sits where Save goes. Backup & Restore has "Restore: Restore…" beside "Previous Data: Restore".
- **C19**: Apple Health's "No data from Apple Health" could mean denied or nothing recorded; the fix is in a long footer, and nothing says how to stop syncing.
- **C20**: with notifications denied, the reminder switches still look usable; the footer's 7-day stop has no reason.
- **C21**: Settings panes repeat their title as the section header.

## Plan Clarifications

The user handed questions to the coordinator for this run. **Coordinator** rows come from the coordinator's triage (`triage.md`, "Coordinator judgements") or its brief for this plan. **(Coordinator)** rows were decided while writing the plan, with the reason.

| Question | Answer |
| --- | --- |
| Gear on all five tabs, or Today plus contextual links? (D4) | **Coordinator**: the gear on all five iPhone tabs, in the same position. |
| Where on the bar does the gear go? | **(Coordinator)**: the leading edge, first item (`.topBarLeading`), on every tab. Each screen's own actions are on the trailing side, in different numbers per screen, and iOS moves the last trailing items into More when the bar is full (Foods, larger text). The gear would then move about or vanish on Foods. The leading edge is empty on four tabs; on Foods, Edit sits after the gear. iPad gets the same item. The Mac is unchanged (Settings window, ⌘,). |
| Keep an in-tip off switch? (D6, C18) | **Coordinator**: no. Tips keep only TipKit's close button, and Settings gets the control. |
| What is the Settings control? | **(Coordinator)**: verified against the code, Settings has no tips switch today, only Show Welcome and Tips Again (the findings assumed one). Settings > About gains a **Show Tips** toggle (the welcome toggle's name, already in the glossary), above Show Welcome and Tips Again, on iPhone, iPad and the Mac's About tab. Off turns every tip off; on turns tips back on without showing again tips already seen (Show Welcome and Tips Again still does that). |
| Enlarge small targets how? (D7) | **Coordinator**: enlarge them. **(Coordinator)**: one shared modifier gives an icon-only control a 44-point minimum hit area with a rectangular content shape, on iOS only (the Mac uses a pointer, and a 44-point frame would bloat its rows and toolbars). It goes on the controls D7 names that still exist when this plan runs, and on any icon-only row or banner button plans 70, 71 and 72 add. |
| Curly apostrophes: how is it kept fixed? (D14) | **Coordinator**: curly apostrophes everywhere, a rule in `docs/ui-text.md`, and a grep check in CI or a test. **(Coordinator)**: a shell check in `.github/scripts/`, run in the Linux job (which draft PRs run too). Swift has no character literals, so any straight apostrophe outside a comment is inside a string: the check flags every one, except entries in an allowlist file, each with a reason. |
| What stays straight? | **(Coordinator)**: text that isn't shown to the user and must match other text exactly: Foundation Models prompts in `LabelScanning` (changing them can change scan results, plan 37), `SpokenFoodMatcher`'s spoken-name data, `RecipePageText`'s patterns for recipe pages, and Siri invocation phrases if any have one (they never change). Developer tools (`ReferenceFoodsGenerator`, `ReferenceFoodSources`) are outside the check. Everything else is converted, including log messages, since changing them is harmless and keeps the rule simple. |
| Curly quotation marks too? | **(Coordinator)**: the rule covers apostrophes and quotation marks. Only one UI string uses straight double quotes (`FoodForm.swift`, "For example \"1 cup\" …"); it is fixed by hand. The check covers apostrophes only: straight double quotes are Swift's string syntax, so a grep can't tell them apart. |
| Which alerts get a next-step button? (D15) | **Coordinator**: only the two file alerts. **(Coordinator)**: they are Backup & Restore's message alert (`BackupFlow`) for an opened backup that can't be restored, and Foods' "Can’t Import Recipe" alert (`FoodsView`) for a recipe file. Each gets **Choose Another File…** (it opens the same file picker as Restore from Backup… or Import Recipe File…) and **Cancel**, but only when another file can help: a file that can't be read, isn't a backup or recipe, is damaged, or (recipes) is too large. "Update HealthTracker First" / a newer recipe version and "This Is a Recipe" / "This is a HealthTracker backup" keep OK: another file of the same kind won't help, and their message already names the next step. Other alerts (export results, recipe save errors, photo preview, the recipe review's import error) keep OK, as rule 1 allows. |
| Where does Fresh Start's button go? (D21, C22) | **Coordinator**: out of the Save position. **(Coordinator)**: on iPhone and iPad, a full-width destructive **Erase All Data** button in its own section at the end of the form, with Cancel left in the bar. The Mac keeps its `.destructiveAction` button: in a Mac sheet that is the bottom bar, set apart from Cancel, not the Save spot. The identifier `fresh-start-confirm` stays. |
| What does the Health "No data" text say? (C19) | **Coordinator**: explain denied versus none. **(Coordinator)**: HealthKit hides whether reading is allowed, so the app can't tell which. When Active Energy shows "No data from Apple Health", a footnote under that row says both causes and the fix. The pane footer drops the "No data" sentence and adds how to stop syncing: turn off HealthTracker's access in the Health app. Draft wording is under "Apple Health pane" below. |
| Reminders when notifications are denied? (C20) | **Coordinator**: they look disabled. **(Coordinator)**: while permission is denied, the switches and time pickers are disabled and keep their values (a revoked permission keeps Breakfast on, as now). The footer is reworded to give the reason for the 7-day stop. Verified against the code: `ReminderPlanner.windowDays` is 7, and the app re-plans each time it starts or becomes active, so "start again when you open it" is true. The number comes from `windowDays`, not typed into the text (rule 11). |
| Which headers go? (C21, D17) | **Coordinator**: drop repeated Settings section headers. **(Coordinator)**: the header goes wherever it equals its pane's title: Units ("Units"), Reminders ("Reminders"), Apple Health ("Apple Health", iOS and Mac) and Backup & Restore ("Backup & Restore"). It goes on the Mac too: its Settings window already shows the pane's title, so one code path is simpler. The welcome's Units step also loses the header; its navigation title already says Units. |
| D17's larger-text row icons ("Re-minders")? | **(Coordinator)**: left to plan 81 (larger text pass), which adds accessibility-size evidence for Settings first. This plan only drops the headers. |
| What is the "Previous Data" row renamed to? (C22) | **Coordinator**: rename the row label only. **(Coordinator)**: **Undo Last Restore**, the reviewer's wording; its detail line already says "Undoes the last restore or Fresh Start". The button ("Restore"), its VoiceOver label and the File menu command keep "Restore Previous Data", the glossary's name. |
| C18's half-width Connect Apple Health on Today? | **(Coordinator)**: plan 69 (implementing now) rebuilds Today's top. After merging `main` with plan 69 in it, check Today's first-run screenshot. If Connect Apple Health still wraps in a half-width column, give it a full-width row under the figures; if not, nothing to do. |
| Is backwards compatibility needed? | **(Coordinator)**: nothing beyond the usual rules. No schema, backup or Health change. The onboarding JSON keeps its fields (`tipsOff` is reused by the new toggle), so stored state still decodes. |
| Overlap with other plans? | **Coordinator**: no wording changes to "New Weight Entry", "Log Weight" or "Record your weight…" (plan 77). **(Coordinator)**: also not touched here: Today's meal rows (plan 69), the Foods toolbar's contents (plan 75), the Log's day bar label (plan 71), undo banners (plan 72). This plan only adds the hit-target modifier to their icon-only buttons. If the apostrophe pass meets a string another open plan is rewriting, take that plan's wording when merging. |
| Refinement: how does the hit-target test find the day chevrons? | Auto-resolved (refinement): by their labels, "Previous Day" and "Next Day", as `QuickLoggingTests` and `RecipeTests` already press them; no new identifiers. Trends' inspector has its own Previous and Next (`trends-inspector-previous`/`-next`, iPad and Mac only) and gets the modifier too if they are icon-only. |
| Refinement: does the Show Tips toggle need a menu command or undo? | Auto-resolved (refinement): no. Settings preferences (Units, Reminders) have neither; the Mac rule covers features and data changes, and Help > Show Welcome and Tips Again stays the command. The toggle changes only device-local onboarding state. |
| Refinement: does a leading gear clash with iPad's sidebar button? | Assumption (refinement): iPad's `.sidebarAdaptable` tab view puts its sidebar button at the leading edge too; the gear sits after it. Check the iPad screenshot (`ui-evidence` label run); if the two crowd each other, use `.topBarLeading` only on iPhone and the default placement on iPad, keeping one position per device. |
| Refinement: which README passage says where Settings is? | Auto-resolved (refinement): README's overview ("iOS has a tab bar … with Today, Log, Foods, Weight and Trends") never says; it gains "each with a Settings button". |

## Executive Summary

A UX review of the iPhone app found a set of small problems that each cost a moment: Settings can be reached only from Today; the first thing a new user sees is a tip whose most prominent button turns tips off; a few icon-only buttons are smaller than a fingertip; punctuation mixes straight and curly apostrophes; and Settings has repeated headers, a reminders screen that looks usable when notifications are off, an ambiguous Apple Health status, a confusing "Previous Data" row and a red Erase button in the spot where Save usually is.

This plan fixes them in place. The Settings gear goes on every tab, at the leading edge. Tips lose Turn Off Tips and keep TipKit's close button; Settings > About gains a Show Tips switch. A small shared modifier gives icon-only controls a 44-point hit area on iOS. A scripted pass makes apostrophes curly, a new `docs/ui-text.md` rule records it, and a CI check in the Linux job keeps it so. The two file alerts gain Choose Another File…. The Settings and Fresh Start changes are layout and text only.

Nothing changes in the data model, backups, Health sync, Siri or the watch. The only new rule in HealthCore is turning tips back on. Every change is checked by gate UI tests (the gear on each tab, the tips switch, hit-target sizes, denied reminders, the file alerts) and the CI check, with screenshots of the changed screens in the PR.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Settings gear is only on Today (`RootView.swift`, `if section == .today`) | A gear at the leading edge of every tab's bar, iPhone and iPad; one Settings sheet for the window | D4: units, goals and Apple Health from any tab |
| Each tip's one action is a prominent "Turn Off Tips" | Tips have no action, only TipKit's close button | D6, C18: the first thing a new user sees shouldn't be "turn help off" |
| No tips switch in Settings | Settings > About: Show Tips toggle above Show Welcome and Tips Again | Somewhere to turn tips off once the tip action goes |
| Day chevrons, favourite star, Today's "+", banner dismiss draw at glyph size | Icon-only controls get a 44-point minimum hit area on iOS through one modifier | D7: easier to hit |
| About 120 straight apostrophes in shown text, about 40 curly | All shown text curly; `docs/ui-text.md` rule 15; a CI check with an allowlist | D14: one style, kept by a script rather than review |
| Backup and recipe file alerts end in OK | Choose Another File… and Cancel when another file can help | D15: the next step in the alert |
| Fresh Start's Erase All Data is the bar's trailing button on iOS | A full-width destructive button at the end of the form on iOS; Cancel in the bar | D21, C22: red action not where Save goes |
| "No data from Apple Health" with the fix in a four-line footer | A footnote under the row naming both causes and the fix; the footer says how to stop syncing | C19 |
| Reminder switches look usable when notifications are denied | Disabled (values kept) while denied; footer explains the 7-day stop | C20 |
| Units, Reminders, Apple Health and Backup & Restore repeat the pane title as a header | No header where it equals the pane title | C21, D17 |
| Backup & Restore row "Previous Data" | Row label "Undo Last Restore"; button and command keep their names | C22 |

### Background

- **Settings presentation (iOS).** `RootView` (`HealthTracker/App/RootView.swift`) builds a `TabView` with one `NavigationStack` per section and adds the gear only for `.today`, with the `.sheet(isPresented: $settingsShown)` on the button. `settingsShown` is also read by the welcome claim (`claimWelcome`) and the opened-backup check (`canPresentOpenedFile`), so one window-level flag must stay. `SettingsView` counts open sheets in `ReminderRouter.openSettingsSheets`. Trends' empty card and Today's goal row present their own `SettingsView(initialPane: .myGoals)`; they are unchanged.
- **UI test helpers.** `showSettings` (`HealthTrackerUITests/UITestSupport.swift`) switches to Today only when `open-settings` isn't found, then presses it; `closeSettings` waits for `open-settings` to be hittable. Both keep working with the gear on every tab. The comment saying Today holds the button becomes wrong; fix it (it makes the PR run every gate test, which the apostrophe pass, touching most mapped folders, does anyway).
- **Tips.** `HealthTracker/Onboarding/ScreenTips.swift` gives every tip a `turnOffTipsAction()`; `ScreenTipModifier` handles it. `Onboarding` (app) and `OnboardingRules` (HealthCore, `Sources/HealthCore/Onboarding/Onboarding.swift`) have `tipsTurnedOff` but nothing to turn tips back on except `shownAgain`. `WelcomeTests.testTurnOffTips` and `testEvidenceWelcomeAndTips` find tips by the "Turn Off Tips" button. TipKit's close button invalidates only that tip.
- **Small controls.** `DayNavigationBar` (`Log/DayNavigation.swift`), `FavoriteButton` (`Foods/Favorites.swift`), `MealTypeRow`'s "+" (`Today/TodayView.swift`, may be gone after plan 69), `LogAgainBanner`'s dismiss (`Log/LogView.swift`, may be reworked by plans 70 and 72).
- **Apostrophes.** Straight ones appear in about 40 Swift files, the most in `HealthCore/Siri/SiriAnswers.swift`, `LabelScanning/ScanFailure.swift`, `Scanning/ScanFoodSheet.swift`, `Scanning/PendingScansSection.swift` and `Foods/RecipeEditor.swift`. Tests that compare those strings (HealthCore, HealthIntents, HealthStore, LabelScanning package tests, UI tests) change with them. `HealthTracker/Info.plist` is run through the C preprocessor; a curly apostrophe is not a `'` to it, so converting is safe there (and removes the odd-apostrophe hazard).
- **File alerts.** `BackupFlow.load(_:)` maps `HealthBackupError` to `BackupMessage`s shown by one alert with an OK button (`backup-message-ok`). `FoodsView` shows `RecipeImportFailure` (`Sharing/RecipeImportReviewSheet.swift`: `RecipeImportFile.load`, `SharedRecipeError.message`) in "Can’t Import Recipe" with OK (`import-recipe-file-error-ok`). `BackupUITests.dismissMessage` and `RecipeSharingTests.dismissMessage` press "OK".
- **Fresh Start.** `Backup/FreshStartSheet.swift` puts Erase All Data in `.destructiveAction` during `.confirm`. `BackupUITests` presses `fresh-start-confirm` and waits for it to settle.
- **Apple Health pane.** `Settings/HealthSettingsSection.swift`: `statusText` returns "No data from Apple Health" for Active Energy when connected, synced, and no `DailyActivity` exists. README "Health integration" quotes it.
- **Reminders.** `Settings/RemindersSettingsSection.swift`: `ReminderScheduler.authorization == .denied` shows the denied notice and Open Settings; switches stay enabled. `ReminderTests.testSettingsStates` covers `denied` and `revoked` through `-reminder-permission`.
- **Backup & Restore rows.** `Settings/DataSettingsSection.swift`, `row(title:detail:button:…)`.
- **Plans in flight.** 67, 68, 69 are being implemented; 70 to 79 come first in the implementation order (`triage.md`). This plan runs after them, so merge `main` first and apply each change to the code as it then is.

## Architectural Approach

```mermaid
flowchart LR
    subgraph Nav["Navigation"]
        G[Gear on every tab<br/>RootView, one sheet]
        H[minimumHitTarget modifier<br/>HealthTracker/Shared]
    end
    subgraph FirstRun["First run"]
        T[Tips: no action<br/>ScreenTips]
        S[Settings > About<br/>Show Tips toggle]
        R[HealthCore<br/>OnboardingRules.tipsTurnedOn]
        R --> S
    end
    subgraph Text["UI text"]
        A[Curly apostrophe pass]
        C[check-ui-apostrophes.sh<br/>+ allowlist, Linux CI job]
        U[docs/ui-text.md rule 15]
        A --> C
        U --> C
    end
    subgraph Settings["Settings and alerts"]
        F[File alerts:<br/>Choose Another File…]
        E[Fresh Start button in form]
        HP[Health No data footnote]
        RM[Reminders disabled when denied]
        HD[No repeated headers,<br/>Undo Last Restore]
    end
```

### Settings Gear on Every Tab
**Objective**: reach Settings from any tab, from the same place.

In `RootView`'s iOS `content`, every section's `NavigationStack` gets the gear as a `ToolbarItem(placement: .topBarLeading)`, the first item there, with the existing label, `gearshape` icon and `open-settings` identifier. The `.sheet(isPresented: $settingsShown) { SettingsView() … }` moves off the button to the `TabView`, so the window has one Settings sheet and `settingsShown` keeps its meaning for the welcome claim and opened files. On Foods, Edit follows the gear on the leading side; whatever plan 75 leaves on the trailing side is unchanged.

`SettingsTests` gains an iOS gate test: on each of the five tabs the gear exists, sits at the same horizontal position (within a point), and opens Settings. The evidence test for Settings adds a screenshot of the bar on Log and Foods.

### Quieter Screen Tips and a Show Tips Switch
**Objective**: tips that help without pushing "turn help off", and a lasting place to switch them.

- `ScreenTips.swift`: remove the action from all five tips and the action handler from `ScreenTipModifier`. TipKit's close button remains. The tips keep their text.
- HealthCore: `OnboardingRules.tipsTurnedOn(_:)` clears `tipsOff` and leaves `welcomeSeen` and `tipGeneration` alone, so tips already closed stay closed. A Linux test covers it.
- App: `Onboarding.turnOnTips()` applies it and saves.
- `AboutSettingsView`: a **Show Tips** `Toggle` (`settings-show-tips`) bound to `onboarding.tipsOn`, calling `turnOnTips()` / `turnOffTips()`, above Show Welcome and Tips Again. Shown on iPhone, iPad and the Mac's About tab. It changes only device-local onboarding state, so it isn't undoable, like Show Welcome and Tips Again. It needs no menu command: it is a preference in the Settings window, and Help > Show Welcome and Tips Again remains the command.
- `WelcomeTests`: `testTurnOffTips` becomes a test that Today's tip shows no Turn Off Tips button, closes with its close button, and that turning Show Tips off in Settings > About leaves Log without a tip. The evidence test finds the tip by its title instead of the removed button.

### Larger Hit Targets
**Objective**: icon-only controls that are easy to hit on iPhone.

A `minimumHitTarget()` view modifier in `HealthTracker/Shared/` sets a 44 × 44 point minimum frame and `.contentShape(.rect)` on iOS, and does nothing on macOS. Apply it to: the Log's Previous Day and Next Day buttons, `FavoriteButton`, Today's per-meal Add Food button if plan 69 kept it, the Log Again banner's Dismiss, and any icon-only buttons plans 70 to 72 added to Add Food rows or banners. Search `HealthTracker/` for `.labelStyle(.iconOnly)` on buttons to make sure none in a list row or banner is missed; toolbar items are already sized by the system and are left alone.

A gate test on iOS reads the frames of the day chevrons (found by their "Previous Day" and "Next Day" labels) and a favourite star in Add Food and asserts each is at least 44 points both ways. Put it in classes that already open those screens (Log and Add Food tests) rather than a new class, so the selection map needs no new entry.

### Curly Apostrophes and Their Check
**Objective**: one apostrophe style in everything a person reads or hears, kept by a script.

1. **Rule.** `docs/ui-text.md` gains rule 15, "Curly apostrophes and quotation marks": shown and spoken text uses ’ and “ ”, never ' or ". Good: "Can’t Import Recipe". Bad: "Can't Import Recipe". It names the check and the allowlist.
2. **Check.** `.github/scripts/check-ui-apostrophes.sh` scans `HealthTracker/`, `HealthTrackerWatch/`, `HealthTrackerWatchWidgets/`, `HealthTrackerWatchShared/` and `Packages/*/Sources/` (except `ReferenceFoodsGenerator/` and `ReferenceFoodSources/`) `.swift` files, plus the app and watch `Info.plist` files and `project.yml`'s `INFOPLIST_KEY_` lines. In Swift it ignores comment lines and trailing `//` comments, then reports every line with a `'`, as `file:line: text`, unless the line matches an entry in `.github/scripts/ui-apostrophe-allowlist.txt` (`path` plus a fixed substring, and a `#` reason). It exits 1 on any report. It runs as a step in CI's `linux` job (which draft PRs also run). Workflow changes are linted with `actionlint`.
3. **Pass.** Convert every reported apostrophe to ’ in sources, and update the tests that compare those strings (HealthCore, HealthIntents, HealthStore and LabelScanning tests, UI tests). Allowlist the prompts, spoken-name data and recipe-page patterns described in Plan Clarifications, each with its reason. Fix `FoodForm.swift`'s straight double quotes by hand. Don't reword anything; only the character changes (strings plan 77 rewords stay as they are, apart from their apostrophes).

### File Alerts With a Next Step
**Objective**: when a chosen file can't be used, offer to choose another.

- `BackupMessage` gains a flag for offering another file, set for "Couldn’t Open the File", "Backup Is Damaged" and "Not a HealthTracker Backup". When set, the alert shows **Choose Another File…** (`backup-message-choose-file`), which opens the backup file picker as Restore from Backup… does, and **Cancel** (role `.cancel`); otherwise OK as now.
- `RecipeImportFailure` gains the same flag, set when the file couldn't be read or is `notARecipe`, `damaged` or `tooLarge`. Foods' alert then shows **Choose Another File…** (`import-recipe-file-choose-file`), which reopens the recipe file picker, and **Cancel**.
- The decision stays beside the messages in the app, where the messages are built; it is presentation, not data logic.
- `BackupUITests.testOpeningAFileThatIsNotABackupShowsAMessage` checks the button exists and closes with Cancel; a recipe-sharing refusal test does the same. Their `dismissMessage` helpers press Cancel or OK, whichever the alert has. Tests don't drive the system file picker.

### Fresh Start's Erase Button
**Objective**: the red action away from where Save goes.

On iOS, `FreshStartSheet` drops the `.destructiveAction` item and ends the confirm form with a section holding a full-width `Button("Erase All Data", role: .destructive)` (`fresh-start-confirm`). Cancel stays in `.cancellationAction`. The erasing, erased and failed phases are unchanged. The Mac keeps the toolbar button. `BackupUITests` scrolls to `fresh-start-confirm` before pressing it if it isn't visible.

### Apple Health Pane
**Objective**: say what "No data" can mean and how to stop syncing.

In `HealthConnectionSection`, when Active Energy shows "No data from Apple Health", a footnote follows that row. Draft:

> Either nothing is recorded yet, or reading Active Energy is turned off. To check, open the Health app, tap your profile, then Apps > HealthTracker.

(iOS-only code, so "tap" is allowed by rule 10.) The section footer becomes:

> HealthTracker reads weight and Active Energy from Apple Health, and writes the weights and food you log. To stop syncing, turn off HealthTracker’s access in the Health app.

The footnote has an identifier (`health-no-data-help`). If the UI test fakes can reach a connected, synced state with no Active Energy, `HealthUITests` checks the footnote; otherwise the Apple Health screenshot covers it and the PR says so.

### Reminders When Notifications Are Denied
**Objective**: switches that don't look usable when they can't be.

In `ReminderRows`, while `reminders.authorization == .denied`, the toggles and time pickers are `.disabled(true)`; their values are unchanged (revoked keeps Breakfast on and its time visible). The footer becomes, with the day count from `ReminderPlanner.windowDays`:

> A reminder is skipped when that meal or the day’s weight is already logged. Reminders are kept on this device only. They pause after 7 days without opening HealthTracker, and start again when you open it.

`ReminderTests.testSettingsStates` asserts the toggles aren't enabled in the denied and revoked states, and still have their values. README "Reminders" gets the same reason.

### Settings Headers and Row Label
**Objective**: no repeated titles; a clear Undo row.

- Remove the section header from `UnitsSettingsSection`, `RemindersSettingsSection`, `HealthSettingsSection` (both platforms) and `DataSettingsSection`. Footers stay.
- In `DataSettingsSection`, the "Previous Data" row's title becomes "Undo Last Restore". Its button text ("Restore"), VoiceOver label ("Restore Previous Data"), detail line and identifier stay.
- `SettingsTests`' evidence screenshots show the panes; no test reads these headers.

### Today's Connect Apple Health (C18, conditional)
**Objective**: check C18's layout point after plan 69.

After merging `main`, look at Today's first-run screenshot (TodayTests evidence). If Connect Apple Health still wraps in a half-width column, give it its own full-width row under the summary figures. If plan 69's layout already fixed it, record that in the PR and change nothing.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Five sheets bound to one flag**: leaving `.sheet` on each tab's button would attach five presenters to `settingsShown`.
    - **Mitigation**: one `.sheet` on the `TabView`; the gate test opens Settings from every tab.
- **Gear identifier on five tabs**: `open-settings` exists once per tab, and XCUITest might match a hidden tab's.
    - **Mitigation**: helpers use `firstMatch` and the current tab's gear is the hittable one; the new test presses the gear after selecting each tab. If a hidden tab's button is matched, give the identifier a hittable filter in the new test only.
- **iPad's sidebar button**: a leading gear may crowd the sidebar toggle of iPad's adaptable tab view.
    - **Mitigation**: check the iPad screenshot; if crowded, use the leading edge on iPhone only (see Plan Clarifications).
- **TipKit without actions**: the popover's look changes; the close button must still exist.
    - **Mitigation**: the WelcomeTests gate test closes the tip with its close button on iOS and macOS.
- **Apostrophe pass changes behaviour**: a converted string that something matches exactly (a prompt, a parser pattern, a Siri phrase, a test) could break.
    - **Mitigation**: the allowlist keeps those; all package tests run on the Mac VM (`packages`) and HealthCore on Linux; UI tests run on CI. The pass changes only the character, never the words.
- **The check's false positives**: an apostrophe in a raw-string regular expression or a multi-line string.
    - **Mitigation**: each goes in the allowlist with a reason; the script prints the exact lines.
- **Hit-target frames in a List row**: a 44-point frame could make rows taller.
    - **Mitigation**: the minimum frame only grows a glyph-sized button to the row height iOS already uses (44 points); check the Log, Add Food and Today screenshots for changed row heights.
</details>

<details>
<summary>Implementation Risks</summary>

- **Conflicts with plans 69 to 77**: Today, Log, Add Food, Foods and Weight change before this plan runs.
    - **Mitigation**: merge `main` first; apply the modifier and the apostrophe pass to the code as it then is; don't change those plans' wording or layout.
- **Every gate test runs**: the pass touches most mapped folders, `App/` and `Shared/`.
    - **Mitigation**: accepted. Run `ios --changed` and `macos --changed` on a Mac VM before marking ready, so CI's full run is a confirmation.
- **Build warnings**: CI fails on any warning, and app code can't be built on Linux.
    - **Mitigation**: `scripts/mac-vm/run.sh build` before marking ready; if it exits 75, rely on CI and say so.
- **Wording**: the Health footnote and footer, the reminders footer and the Undo Last Restore label are drafts.
    - **Mitigation**: the PR's "Please check" list names them.
</details>

## Success Criteria

### Primary Success Criteria
1. On iPhone and iPad, each of Today, Log, Foods, Weight and Trends shows the Settings gear at the leading edge of its bar, at the same position, and it opens Settings; the Mac is unchanged.
2. No screen tip has a Turn Off Tips button; each closes with its close button. Settings > About has a Show Tips toggle that turns every tip off and back on, on iPhone, iPad and Mac.
3. On iOS, the day chevrons, the favourite star and the other icon-only row and banner buttons have hit areas of at least 44 × 44 points.
4. `check-ui-apostrophes.sh` passes on the branch and fails when a straight apostrophe is added to a UI string; it runs in CI's Linux job; `docs/ui-text.md` has rule 15.
5. An opened file that isn't a usable backup or recipe shows Choose Another File… and Cancel; the other alerts are unchanged.
6. On iOS, Fresh Start's Erase All Data is a full-width button at the end of the form, with Cancel in the bar.
7. Apple Health's "No data from Apple Health" has a footnote naming both causes and the fix; the footer says how to stop syncing.
8. With notifications denied, the reminder switches are disabled and keep their values; the footer gives the reason for the 7-day pause.
9. No Settings section header repeats its pane title; the Backup & Restore row reads "Undo Last Restore".
10. `swift test` passes in `Packages/HealthCore`; the other package tests and every gate UI test pass; the build is warning-free.
11. Screenshots of every changed screen, on iOS and (where it exists) macOS, in light and dark, are in the PR, meeting POST_EXECUTION's Demo Readiness checklist: the gear on Log and Foods, a tip without its action, Settings > About with Show Tips, the Fresh Start sheet, the Apple Health pane with "No data", Reminders denied, Backup & Restore, and both file alerts.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` on Linux and confirm the new `tipsTurnedOn` test runs and everything passes.
2. Run `bash .github/scripts/check-ui-apostrophes.sh` and confirm it exits 0. Add `Text("Don't")` to a scratch copy of a view, run it again, confirm it reports that line and exits 1, then remove the change.
3. Run `actionlint` on `.github/workflows/ci.yml`.
4. `grep -rn "Turn Off Tips" HealthTracker/` finds nothing; `grep -n "if section == .today" HealthTracker/App/RootView.swift` finds nothing.
5. Run `.github/scripts/ui-test-selection.sh --check` and confirm it passes.
6. On a Mac VM: `scripts/mac-vm/run.sh packages`, `build`, `ios --changed` and `macos --changed`; confirm they pass (exit 75: no VM, rely on CI and say so).
7. From the run's xcresult, export the screenshots listed in success criterion 11 and look at each: gear placement on Log and Foods, the tip's buttons, the Show Tips toggle, the Erase All Data button's place, the Health footnote, disabled reminder switches, the "Undo Last Restore" row and no repeated headers. Embed them in the PR. Add the `ui-evidence` label once the code is final, re-run, and remove it after.
8. Read every new or changed string against `docs/ui-text.md` (case, ellipsis, glossary, device-neutral wording outside iOS-only code, curly apostrophes).

## Documentation

- `docs/ui-text.md`: rule 15 (curly apostrophes and quotation marks, the check, the allowlist). Glossary "Tips" row: drop "Turn Off Tips (on a tip)"; "Show Tips" is the welcome's toggle and Settings > About's switch.
- README "Welcome and tips": tips close with their close button; Show Tips in Settings > About turns them all off or on. "Reminders": the 7-day pause and that opening the app starts them again (already partly there). "Health integration": the "No data" footnote and how to stop syncing. "Backup and export": the Undo Last Restore row (Restore Previous Data elsewhere). The overview's iOS sentence says every tab has a Settings button.
- CLAUDE.md: one line under the UI text bullet: shown text uses curly apostrophes, checked by `.github/scripts/check-ui-apostrophes.sh` in the Linux job, with exceptions only in its allowlist.
- AGENTS.md: none exists; nothing else.

## Resource Requirements

### Development Skills
SwiftUI (toolbars, sheets, `TabView`, forms, alerts), TipKit, XCUITest, POSIX shell and GitHub Actions.

### Technical Infrastructure
No new dependency. The check uses `grep`/`sed` in the Linux job's existing `swift:6.4` container. Mac VMs or CI for app builds and UI tests; `actionlint` for the workflow change.

## Integration Strategy

Run after plans 69 to 77 in the coordinator's order. Merge `main` before starting, and again before marking ready, then re-run the apostrophe check: strings added by plans merged in between must pass it too.

## Notes

- Out of scope: D5 (Today's meal rows, plan 69), D8 (Foods toolbar contents, plan 75), D10 and other weight wording (plan 77), D3 and D17's larger-text row icons (plan 81), the "Last backup" date line C22 suggests, and any new alerts.
- Verified against the code, one finding premise was wrong: there is no tips switch in Settings > About today (D6 and C18 assumed one), so this plan adds it.
- Unverified until run on a device or simulator: the exact hit areas before and after (D7), and TipKit's popover appearance without an action.

### Change Log

- 2026-12-16: Created from the UX review findings with the coordinator's decisions (autonomous run).
- 2026-12-16: Refined autonomously: the hit-target test finds the chevrons by label (no new identifiers), Trends' inspector buttons included; the Show Tips toggle needs no menu command or undo; iPad sidebar-button risk and fallback; README overview wording.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 1: Settings gear on every tab]
    002[Task 2: Quieter tips and Show Tips switch]
    003[Task 3: 44-point hit targets]
    004[Task 4: Apostrophe check and rule 15]
    006[Task 6: File alerts and Fresh Start button]
    007[Task 7: Settings panes text and layout]
    001 --> 005[Task 5: Curly apostrophe pass]
    002 --> 005
    003 --> 005
    004 --> 005
    006 --> 005
    007 --> 005
    005 --> 008[Task 8: Docs]
    001 --> 008
    002 --> 008
    003 --> 008
    004 --> 008
    006 --> 008
    007 --> 008
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Screen, Settings and Check Changes
**Parallel Tasks:**
- ✔️ Task 1: Settings gear on every iPhone and iPad tab
- ✔️ Task 2: Tips without Turn Off Tips, and a Show Tips switch in Settings
- ✔️ Task 3: 44-point hit targets for icon-only controls on iOS
- ✔️ Task 4: Apostrophe check script, CI step and ui-text rule 15
- ✔️ Task 6: Choose Another File… in the file alerts, and Fresh Start's button in the form
- ✔️ Task 7: Settings panes: Health No data, denied reminders, headers and row label

### ✅ Phase 2: Apostrophe Pass
**Parallel Tasks:**
- ✔️ Task 5: Convert straight apostrophes to curly across shown text (depends on: 1, 2, 3, 4, 6, 7)

### ✅ Phase 3: Docs
**Parallel Tasks:**
- ✔️ Task 8: README, CLAUDE.md and UI text glossary (depends on: 1, 2, 3, 4, 5, 6, 7)

### Post-phase Actions

Run the CODE_REVIEW hook on the cumulative diff, then POST_EXECUTION (Mac VM runs, screenshots in the PR, `ui-evidence` label for iPad and changed screens).

### Execution Summary
- Total Phases: 3
- Total Tasks: 8

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results
All eight tasks landed in PR #348. The Settings gear is the first leading toolbar item on every iOS tab with one Settings sheet per window; tips lost Turn Off Tips and Settings > About gained Show Tips (`OnboardingRules.tipsTurnedOn`); `minimumHitTarget()` gives icon-only row and banner buttons 44 points on iOS; `.github/scripts/check-ui-apostrophes.sh` (Linux job) with its allowlist, and the curly-apostrophe pass; Choose Another File… in the backup and recipe file alerts; Fresh Start's Erase All Data in the form on iOS; the Apple Health no-data note and stop-syncing footer; reminders disabled while notifications are off, with the pause reason; pane-title section headers removed; the Undo Last Restore row; Today's Connect Apple Health in its own row (C18). README, CLAUDE.md and `docs/ui-text.md` updated.

### Noteworthy Events
- Task routing returned `native-override` (sonnet) for every task. The coordinator's brief has implementers on the session's own model and the tasks share files in one worktree that can't build on Linux, so all eight tasks were implemented in this session rather than by sub-agents.
- Code review gate (`code-review.cjs 80 claude`). It was run a second time by mistake, inside another command, with its output discarded; no fix followed either run. The first run's JSON line, verbatim:

  ```json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code stopped the command because it writes a file in the workspace, and that needs your approval first. Nothing was written.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:276132eb-c8b9-45c8-99da-05cbaf3ff3de\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly `strikethroo-readiness:276132eb-c8b9-45c8-99da-05cbaf3ff3de` plus one trailing newline, in UTF-8. If you approve it, I'll run it again and check the file's bytes with `od -c`. You could also allow shell writes in this workspace through your permission settings. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code stopped the command because it writes a file in the workspace, and that needs your approval first. Nothing was written. This is the command I tried: ```bash printf 'strikethroo-readiness:276132eb-c8b9-45c8-99da-05cbaf3ff3de\\n' > strikethroo-readiness.txt ``` It writes exactly `strikethroo-readiness:276132eb-c8b9-45c8-99da-05cbaf3ff3de` plus one trailing newline, in UTF-8. If you approve it, I'll run it again and check the file's bytes with `od -c`. You could also allow shell writes in this workspace through your permission settings. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ```

  As the shared brief records, the reviewer can't write its readiness file here. An independent general-purpose subagent reviewed `git diff origin/main...HEAD` instead.
  - Fixed: `RecipeTests` still compared a converted string with a straight apostrophe; a Choose Another File… request could stay set when a file opened from outside took the turn, opening the file panel later unasked (cleared when a waiting file is taken, backups and recipes); the every-tab gear check became a stage of `testPanesAboutAndBackup` instead of a new launch; `for … where` in new test code; budget lines for `SettingsTests` and `RecipeSharingTests` raised on purpose; `minimumHitTarget()` keeps the glyph's rectangle as the Mac click area, as the quick-log button had.
  - Ignored with reason: `dismissMessage` pressing the first OK or Cancel (no other such button is on screen in those flows); the apostrophe script's blind spots (an odd number of escaped quotes before ` //` inside a string, multi-line string literals): they miss in the safe direction for comments and no such line exists today.
- iPad: with the gear first in the tab's bar, `closeSettings` pressed it instead of the sheet's Back (the tab's bar stays in the hierarchy behind a sheet). It now presses the sheet's `BackButton` and waits for the sheet to settle: the centred sheet slides as Back hides the keyboard, and the next press missed.
- Tips in UI tests: `Tips.showAllTipsForTesting()` showed a closed tip again over Settings and swallowed the press on Show Tips. Tip tests now get a new empty TipKit datastore per launch. On the Mac a static-text query doesn't find a tip's title, so the tests find it by label among all elements.
- Apostrophe pass also converted log messages, so the check needs no rule to tell them from shown text. Allowlist beyond the plan's list: recipe-page patterns, the HTML entity table and three places that match both apostrophes.
- Alert buttons lose their accessibility identifiers on iOS, so tests find Choose Another File… by title there.

### Necessary follow-ups
- #349: a recipe page's "You’ll need" heading with a curly apostrophe isn't matched.
- #350: the Log's Meal Actions menus keep a glyph-sized hit area on iPhone.
- `SettingsTests` and `RecipeSharingTests` budget seconds are estimates: replace them with measured numbers from the first full run on `main`.

