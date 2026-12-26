---
id: 81
summary: "Add iPhone evidence tests at the largest accessibility text size for Log, Add Food, amount, Foods, food form, scan review, Check Label, Weight, Trends and My Goals (fixing My Goals' mid-push capture), then fix the layouts those screenshots show break"
created: 2026-12-16
---

# Plan: Larger Text Pass

## Original Work Order

> Write Strikethroo plan 81, "Larger text pass", from findings D3, D17 (findings-D-crosscutting.md), C24 (findings-C-progress.md) and the larger-text parts of A18 (findings-A-logging.md) and B22 (findings-B-foods.md). Approach: first add evidence tests at an accessibility text size (launch argument -UIPreferredContentSizeCategoryName per CLAUDE.md; evidence tests switch colour scheme in place) for Log, Add Food, amount screen, Foods, food form, scan review, Weight, Trends, My Goals (fix C24's mid-push capture); then a fix phase driven by those screenshots. Since the fixes are unknown until screenshots exist, structure the plan so phase 1 can merge alone. Many screens are being changed by plans 68–80; schedule this last and say so.

The findings, as written by the reviewers (2026-12-16, iPhone, from CI screenshots and code):

- **D3 (High)**: Accessibility text sizes are tested only on Today and Settings. "Larger text" elsewhere is XL, one step above default, and looks the same as default. The one My Goals shot at the largest size caught the push animation. Add evidence tests at AccessibilityXXXL for Log, Add Food, the amount screen, Foods (with To Review), Weight, Trends, Scan Food and the welcome, then fix what they show. Likely trouble spots (unverified): Log's meal header, the amount presets, Add Food rows with a star, Trends' summary lines.
- **D17 (Low)**: Settings rows break oddly at large text: "Re-minders" hyphenates and wraps under its icon; section headers repeat the pane title. Stack the icon above the title or hide it at accessibility sizes; drop single-section headers that repeat the title.
- **C24 (Low)**: The My Goals screenshot at the largest text size was taken mid-push, so Profile at that size isn't shown. Wait for `settings-form` to settle before the first attachment, then check the Birth Date row.
- **A18 (Low, larger-text part)**: The Log Again banner is a fixed `HStack` in a capsule and will clip at accessibility sizes. Meal headers are one `HStack` (name, time, energy, menu). Stack the banner with `ViewThatFits`; let the header wrap energy under the title at large sizes. Add an evidence test for the Log, Add Food and amount at an accessibility size.
- **B22 (Low, larger-text part)**: No larger-text evidence for the food form, the scan review or Check Label. Add one evidence test at an accessibility size for New Food (scanned, with a flag) and Check Label, then fix what it shows.

## Plan Clarifications

The user delegated questions to the coordinator. "Coordinator" rows follow the triage's coordinator judgements or were decided while writing this plan, with the reason given. No row needs the user.

| Question | Answer |
| --- | --- |
| Do the findings hold against the code? | Coordinator (checked on `main` at a40ac8c): yes. **D3**: only `TodayTests` (AccessibilityL, AccessibilityXXXL) and `SettingsTests` (AccessibilityXXXL) use accessibility sizes; `AddFoodTests`, `EmptyMealsTests`, `ReminderTests`, `BarcodeTests`, `DuplicateFoodTests`, `RecipeTests` and `SiriTests` use `UICTContentSizeCategoryXL`. **C24**: `SettingsTests.testEvidenceMyGoalsLargerText` attaches "My Goals at the largest text size" straight after `openSettings("myGoals", …)` with no `waitUntilSettled`, unlike the light/dark pane loop above it. **A18**: `LogView`'s meal `header` is one `HStack` (name · time, `Spacer`, energy, a `fixedSize` menu) and `LogAgainBanner` is one `HStack` in a capsule. **D17**: `SettingsView`'s iPhone root is a `Form` of `Label(pane.title, systemImage:)` rows. **B22**: no accessibility-size screenshot exists for the food form, the scan review or Check Label. Nothing is dropped. |
| How is the work split so phase 1 can merge alone? | Coordinator: two pull requests from this one plan. **Phase 1** adds the evidence tests and the C24 timing fix only (UI test files, no app code), takes the screenshots, and records what each shows in this plan's "Phase 1 results" section. It merges on its own. **Phase 2** fixes what phase 1 found, in a second PR. Before phase 2 starts, its tasks are refined (`st-refine-plan`) against the recorded results, so fixes are planned from screenshots, not guesses. |
| When does this plan run? | Coordinator (from the work order): **last of the UX plans**, after plans 67–80 and 83 have merged. Plans 68 (amount units), 69 and 71 (Today, Log), 70 and 83 (Add Food, quick calories), 72 (undo banners), 73 (food form), 74 (scan review), 75 (Foods, food detail), 77 (Weight), 78 (My Goals) and 79 (Trends) all change the screens this plan photographs; screenshots or fixes taken earlier would be redone. Plan 82 (Apple Watch) doesn't touch these screens, so it may run before or after. The triage's implementation order already puts 81 after 79. |
| Which text size? | Coordinator: `UICTContentSizeCategoryAccessibilityXXXL`, the largest, as D3 asks and as the existing My Goals and Today tests use. A layout that holds at the largest size holds at the smaller accessibility sizes, and fixes key on `DynamicTypeSize.isAccessibilitySize`, which covers all five. No second size: it would double the launches for little new information. |
| Light, dark or both? | Coordinator: light only. The pass is about layout, which doesn't change with the colour scheme, and dark mode already has evidence on these screens. Each test launches once per seed with `-ui-appearance light` and never relaunches for a colour scheme. If a phase 2 fix changes colours, its screenshot switches to dark in place with `setAppearance(_:in:)`, per CLAUDE.md. |
| Where do the new evidence tests live? | Coordinator: a new iOS-only class, `HealthTrackerUITests/LargerTextTests.swift`, except My Goals, which stays in `SettingsTests.testEvidenceMyGoalsLargerText` (the C24 fix is there). One class keeps the pass runnable on its own (`scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/LargerTextTests`) and makes any later PR that touches it re-run every larger-text screenshot. A new class needs no `ui-test-selection.sh` map entry (a changed test file selects its own class), and the navigation helpers it needs (`select(section:…)`, `search`, `openScanFoodPhotos`, `openSettings`, `scroll(to:in:)`, `waitUntilSettled`, `attachScreenshot`) are already shared in `UITestSupport.swift`, which phase 1 must not change (a change there runs every gate test). |
| How many launches, with which seeds? | Coordinator: one launch per seed, grouped by screen, each test under the 5-minute allowance (split a test rather than raise `executionTimeAllowance`). Log, the Log Again banner, Add Food and the amount screen: `-seed-sample-data` (three weeks of meals with serving-based foods, so presets show). Foods with To Review, a food's form and Check Label: `-seed-pending-scans` with `-stub-label-scanner` (as `BarcodeTests` uses). Scan review with a flag: `-stub-label-scanner`, through the stubbed scan `ScanFlowTests` already drives. Weight: `-seed-weight-goal full` (weights plus a goal, so plan 77's header shows). Trends: `-seed-trends`. My Goals: the existing `-seed-weight-goal full` launch. The implementer uses whichever seeds the merged plans 67–80 left for these screens if they changed. |
| Is the welcome or the Scan Food camera sheet included, as D3 listed? | Coordinator: no. The work order's list leaves both out. Plan 78 rewrites the welcome (C3, C23), so its own evidence should cover it; the camera sheet already switches layout with `ViewThatFits`. If plan 78 merged without an accessibility-size welcome screenshot, open an issue rather than widening this plan. |
| Which parts of A18, B22 and D17 does this plan take, given plans 71, 73 and 80 list them too? | Coordinator: only the larger-text parts. **A18**: the Log Again banner and meal header layouts at accessibility sizes (plan 71 keeps the favourite star's VoiceOver label and its own Log changes). **B22**: the accessibility-size evidence and fixes for the food form, scan review and Check Label (plan 73 keeps any VoiceOver work). **D17**: the Settings row icon and hyphenation at accessibility sizes (the repeated section headers are C21, in plan 80). If plan 71, 73 or 80 already fixed one of these, phase 2 confirms it in the screenshot and does nothing more. |
| How are layouts fixed? | Coordinator: with SwiftUI's own tools: `ViewThatFits`, or `AnyLayout` switching an `HStack` to a `VStack` on `dynamicTypeSize.isAccessibilitySize`, letting text wrap instead of truncating, and keeping controls at full size. Never cap the text size (`.dynamicTypeSize(...)` limits) or shrink it (`minimumScaleFactor`) to make a layout fit: that undoes the user's setting. Changes are iOS layout only; `isAccessibilitySize` is false on the Mac, so the Mac layout doesn't change. No HealthCore change: there are no rules here, only layout. |
| Does phase 2 add gate tests? | Coordinator: no. Layout at a text size is screenshot evidence, which is what evidence tests are for (README "UI test selection"). A fix that changes behaviour (not only layout) would need a gate test, and that is out of scope here. |
| Is backwards compatibility needed? | Coordinator: nothing to keep. No schema, backup, sync or stored data changes. |
| Refinement: how is the plan executed across two PRs without being archived after phase 1? | Assumption (refinement, from `st-execute-blueprint` archiving a plan when all its tasks are done): phase 1's tasks are run on their own (`st-execute-task` per task, or the blueprint stopped after phase 1), and the plan stays in `plans/` with phase 2's tasks open. Phase 2's run archives it. |
| Refinement: what if phase 1 finds nothing beyond the known candidates? | Coordinator (refinement): phase 2 still runs, with only the confirmed candidates (meal header, Log Again banner, Settings rows). A candidate the screenshot shows fine is recorded as OK and not changed. If nothing at all is broken, phase 2 closes with a PR that only archives the plan. |
| Refinement: does the new class need a durations-table or iPad-list entry? | Auto-resolved (README "UI test shards", `ui-test-selection.sh`): no. A class missing from `ui-test-durations.txt` counts as 60 seconds and is still run; the table is refreshed from full runs by the usual routine. iPad is not part of this pass (iPhone first, per the triage), so no iPad-list entry. |
| Refinement: how are default-size layouts checked unchanged in phase 2? | Coordinator (refinement): phase 2's evidence runs only for changed test classes, so add the `ui-evidence` label once the code is final, re-run, compare the changed screens' default-size screenshots with the same ones in `main`'s latest `ui-media`, and remove the label. |
| What changed in the banners since this was written? | Note (2026-12-22): plan 87 made `ActionBanner` one line with no Dismiss button, which goes by itself. At accessibility sizes the message wraps with the action below. Check that layout here instead of fixing it, and ignore mentions of keeping Dismiss. |
| Refinement 2 (2026-12-25): which findings does phase 2 fix? | Coordinator: every layout problem in "Phase 1 Results", the minor ones too where the fix is small. The meal header and the Log Again banner are already fine and aren't touched. |
| Refinement 2: how should charts look at these sizes? | Coordinator: fewer axis and value labels, so nothing overlaps or is cut, at the same chart height. The values stay readable in the card or by VoiceOver. |
| Refinement 2: what about the other three product decisions? | Unresolved, waiting for the user: whether the Log's day and calorie summary scroll away, whether Trends' range picker becomes a menu, and whether Name and Brand in the food form grow to several lines. Nothing changes there, so the food form's name and brand still truncate at these sizes. |
| Refinement 2: what goes in the chart when a weight goal is set? | Auto-resolved (`WeightCard` in `TrendCards.swift`): "Goal Weight" is drawn over the plot in caption text, which can't fit at these sizes. The legend names the line instead, and the note for a goal off the axis goes under the chart. No seed photographed this, so the Weight evidence test gains Trends screenshots with a goal. |
| Refinement 2: can the long barcode and "Polyunsaturated" stop breaking? | Assumption: no. One word is wider than the row at the largest size, and shrinking it is against the plan's rules. Both stay as they are; every character shows. |
| Refinement 2: how is the default size shown to be unchanged? | Auto-resolved (coordinator's instruction): the same default-size evidence tests run on a Mac VM on `main` and on this branch, and the screenshots are compared. The `ui-evidence` label is a fallback only. |

## Executive Summary

People who use the largest text sizes can't be sure most of the app works for them, because nobody has looked. The only screenshots at accessibility sizes are of Today and Settings, the other "larger text" screenshots are one step above default, and the one of My Goals caught the push animation. This plan first takes those screenshots for the screens people use every day (Log, Add Food, the amount screen, Foods, the food form, the scan review, Check Label, Weight, Trends and My Goals), then fixes whatever they show is broken.

Phase 1 adds evidence tests only: a new `LargerTextTests` class and a one-line timing fix in the existing My Goals test. It changes no app code, so it can merge alone, and its PR records what each screenshot shows. Phase 2 fixes those problems, starting with the ones code reading already predicts (the Log's meal header and Log Again banner, the Settings rows), using SwiftUI's own adaptive layouts and never by capping or shrinking text.

The plan runs last of the UX plans, after 67–80 and 83 have merged, because those plans change nearly every screen it photographs.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Accessibility-size screenshots exist only for Today and Settings; other "larger text" tests use XL, which looks like default. | Every listed screen has a screenshot at AccessibilityXXXL in `LargerTextTests` (My Goals in `SettingsTests`). | Nobody can tell whether the Log, Add Food or Foods work at large text (D3, A18, B22). |
| The My Goals screenshot at the largest size is taken mid-push. | It waits for `settings-form` to settle, and a Birth Date row screenshot is added. | The current shot proves nothing (C24). |
| The Log's meal header is one row (name · time, energy, menu); the Log Again banner is one row in a capsule. | Both wrap or stack at accessibility sizes, so nothing clips or truncates. | Predicted clipping at large text (A18). |
| Settings rows hyphenate ("Re-minders") and wrap under their icons at large text. | At accessibility sizes the row title reads whole (icon stacked or hidden). | D17. |
| Other screens: unknown. | Whatever phase 1's screenshots show broken is fixed, and the after-screenshots are in the phase 2 PR. | The fixes can't be known until the screenshots exist. |

### Background

- CLAUDE.md and README "UI test selection": an evidence test only takes screenshots, is named `testEvidence…`, launches once per seed and switches colour scheme in place; larger text keeps its `-UIPreferredContentSizeCategoryName` launch argument. Evidence tests run on a PR only for the UI test classes it changes, or for every class with the `ui-evidence` label.
- Existing larger-text tests to follow: `TodayTests.testEvidenceLargeTextAndDarkModeScreenshots` and `SettingsTests.testEvidenceMyGoalsLargerText`.
- `-seed-sample-data` gives three weeks of meals, weights and a calorie goal (`HealthTracker/Backup/SampleData.swift`). `-seed-pending-scans` gives a peanut butter correction (Check Label), a new food's draft and an unfinished scan (`UITestSeed+Barcodes.swift`).
- Phase 1 must not touch `UITestSupport.swift`: a change there runs every gate test on the PR.
- Apple code can't be built in the Linux VM. Tests and screenshots come from the Mac VMs (`scripts/mac-vm/run.sh`) or CI.

## Architectural Approach

```mermaid
flowchart LR
  A[Plans 67-80 and 83 merged] --> B[Phase 1: LargerTextTests + C24 fix]
  B --> C[Screenshots at AccessibilityXXXL]
  C --> D[Record results in this plan; PR 1 merges]
  D --> E[Refine phase 2 tasks from the results]
  E --> F[Phase 2: layout fixes]
  F --> G[After-screenshots; PR 2 merges]
```

### Phase 1: Evidence at the largest text size

**Objective**: show every listed screen at AccessibilityXXXL, so phase 2 fixes real problems, and merge that on its own.

- New file `HealthTrackerUITests/LargerTextTests.swift`, wrapped in `#if os(iOS)` (the Mac has no such text sizes), with a doc comment saying what it is for. Each test launches with `-ui-appearance light` and `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` plus its seed, waits for each screen to settle before attaching (`waitUntilSettled`, or an element that only exists once the push is done), and names screenshots "<Screen> at the largest text size".
- Tests, one launch each (seed choices in Clarifications):
  - **Log, Add Food and amount**: the Log's top with meal headers and entries, scrolled through the day; the Log Again banner (open an earlier day, Log Meal Again Today) and any other banner the merged plans added there (plan 70's and 72's Undo banners); Add Food's start list and search results with favourite stars; the amount screen for a serving-based food, including its presets and unit picker, scrolled to the bottom.
  - **Foods**: the Foods list with To Review; a food's detail and form (plan 75 makes foods open read-only first), scrolled through the form; Check Label for the peanut butter correction.
  - **Scan review**: the stubbed scan's review form, including the flagged field, scrolled through.
  - **Weight**: the Weight screen with its header and list, and the Log Weight form.
  - **Trends**: each range the picker offers, with the chart and summary lines.
- `SettingsTests.testEvidenceMyGoalsLargerText`: wait for `settings-form` to settle before "My Goals at the largest text size" (C24), and add a screenshot scrolled to the Birth Date row (its identifier as plan 78 left it).
- If a test can't reach a screen within its allowance, split the test; don't raise `executionTimeAllowance`.
- Run `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/LargerTextTests -only-testing:HealthTrackerUITests/SettingsTests/testEvidenceMyGoalsLargerText` and `scripts/check-ui-test-map.sh`; fall back to CI on exit 75. Get the screenshots from the run's `ui-media` artifact.
- Phase 1 runs on its own (its tasks only), so the plan isn't archived; see Clarifications.
- Look at every screenshot and record in this plan's "Phase 1 results" section a row per screenshot: screen, OK or the problem (clipped, truncated, overlapping, unreachable, wrapped badly), and the view and file responsible. The PR embeds the screenshots and the same list. PR 1 merges once CI is green.

### Phase 2: Fixes driven by the screenshots

**Objective**: make every problem phase 1 recorded read and work at accessibility sizes, without changing the default-size or Mac layouts.

- Before starting, run `st-refine-plan` on this plan to turn the recorded results into concrete fix tasks, grouped by screen area so each touches few files: Log, Add Food and amount; Foods, food form, scan review and Check Label; Weight, Trends and My Goals; Settings rows.
- Known candidates, to confirm in the screenshots first:
  - Log meal header (A18): at accessibility sizes, put energy on its own line under name · time, with the Meal Actions menu still reachable.
  - Log Again banner (A18): stack the message above the buttons when they don't fit (`ViewThatFits`), keeping Show Today and Dismiss.
  - Settings root rows (D17): at accessibility sizes, let the title read whole: stack the icon above the title or drop it.
- Fix rules: `ViewThatFits` or `AnyLayout` on `dynamicTypeSize.isAccessibilitySize`; text wraps rather than truncates; controls keep their full hit area; no `.dynamicTypeSize` caps and no `minimumScaleFactor`; accessibility identifiers unchanged so gate tests keep finding them; iOS-only effect (Mac unchanged); UI text unchanged unless `docs/ui-text.md` requires it.
- Each fix task updates the matching `LargerTextTests` screenshot step if the fixed state needs a different view to show it. Once the code is final, add the `ui-evidence` label, re-run, use the run for after-screenshots and the default-size comparison, and remove the label (Clarifications).
- Phase 2's run is the one that archives the plan (Clarifications).
- Problems a screenshot shows that need a product decision, or belong to another open plan, become issues instead of being fixed here.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Screenshots taken mid-animation (the C24 problem again)**: a pushed screen or a banner can be captured while it moves.
    - **Mitigation**: wait for each screen with `waitUntilSettled` or a post-push element before attaching; check every screenshot by eye before recording it as OK.
- **Navigating at the largest size is slow or unreliable**: elements sit further down, need more scrolling, or are covered by the keyboard.
    - **Mitigation**: use `scroll(to:in:maxDrags:)` with a larger `maxDrags`, as the My Goals test does; split tests that approach the 5-minute allowance.
- **A fix changes the default-size or Mac layout**: an unconditional stack would change every size.
    - **Mitigation**: key fixes on `isAccessibilitySize` or `ViewThatFits`; the gate tests and existing default-size evidence run on the phase 2 PR for the classes it reaches.
- **Seeds combine badly**: two seeds in one launch may conflict.
    - **Mitigation**: one seed per launch, as chosen in Clarifications.
</details>

<details>
<summary>Implementation Risks</summary>

- **Screens change under the plan**: plans 67–80 and 83 rework these screens.
    - **Mitigation**: start only after they have merged; use the identifiers and flows as they stand then, not as the findings describe them.
- **Overlap with plans 71, 73 and 80**: they list A18, B22 and D17 too.
    - **Mitigation**: this plan takes only the larger-text parts; phase 2 skips any problem the screenshots show already fixed.
- **Phase 2 grows into a redesign**: large text can tempt broad layout changes.
    - **Mitigation**: fix only what the screenshots show broken, with the smallest layout change; anything needing a product choice becomes an issue.
</details>

## Success Criteria

### Primary Success Criteria

1. `LargerTextTests` has evidence tests at AccessibilityXXXL covering Log (with the Log Again banner), Add Food, the amount screen, Foods with To Review, the food form, Check Label, the scan review with a flag, Weight with the Log Weight form, and Trends; each launches once per seed in light mode and stays within the 5-minute allowance.
2. `SettingsTests.testEvidenceMyGoalsLargerText` captures My Goals after the push has settled, plus the Birth Date row.
3. Phase 1's PR embeds every screenshot and this plan's "Phase 1 results" lists each one as OK or with its problem and responsible view; that PR merges without app code changes.
4. Phase 2's PR shows each recorded problem fixed in an after-screenshot at AccessibilityXXXL (or explains why it moved to an issue), and the Log meal header, Log Again banner and Settings root rows read whole at that size.
5. No text-size caps or scale factors were added; default-size screenshots of the changed screens look as before; CI passes with no build warnings.

## Self Validation

Phase 1:
1. Run `scripts/check-ui-test-map.sh` and confirm it passes with the new class.
2. Run `scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/LargerTextTests -only-testing:HealthTrackerUITests/SettingsTests/testEvidenceMyGoalsLargerText` (on exit 75, mark the PR ready and use CI). Confirm every test passes.
3. Download the `ui-media` artifact (`gh run download <run-id> -n ui-media`) or export attachments from the VM's xcresult, open every larger-text screenshot, and confirm each shows the named screen, fully drawn, at the largest text size, with no push or banner animation in progress. Confirm "My Goals at the largest text size" shows the settled form and that the Birth Date row screenshot exists.
4. Fill in "Phase 1 results" from what the screenshots show, embed them in the PR per POST_EXECUTION.md, and read the PR body back to confirm every image loads.

Phase 2:
1. Run `scripts/mac-vm/run.sh packages`, `build`, and `ios --changed` / `macos --changed`; confirm they pass with no warnings.
2. Re-run the larger-text tests as in phase 1, open the after-screenshots, and confirm each recorded problem is gone: no clipped or truncated text, every button visible and reachable.
3. Open the default-size and Mac screenshots CI produces for the changed screens and confirm their layout hasn't changed.
4. Run `git diff origin/main -- HealthTracker | grep -n "^+.*\(minimumScaleFactor\|\.dynamicTypeSize(\)"` and confirm it prints nothing (no caps or scale factors added), except the day bar's existing scale factor, which moved and is now off at accessibility sizes.
5. Embed before and after screenshots in the phase 2 PR and read the body back to confirm the images load.

## Documentation

No README, CLAUDE.md or `docs/` change is needed: the rules for evidence tests and larger text are already in CLAUDE.md and README "UI test selection", and nothing here adds a new rule. The plan file itself records the phase 1 results.

## Resource Requirements

### Development Skills

SwiftUI adaptive layout (Dynamic Type, `ViewThatFits`, `AnyLayout`), XCUITest evidence tests and the project's UI test helpers.

### Technical Infrastructure

The Mac VMs (`scripts/mac-vm/run.sh`) or CI for building and running the UI tests and collecting `ui-media`. No new dependency.

## Integration Strategy

Phase 1 adds test code only. Phase 2 changes iOS layout under accessibility sizes only. Both go through normal PRs; the plan is archived after phase 2 merges.

## Notes

- Schedule: after plans 67–80 and 83 have merged; plan 82 is independent.
- 2026-12-16: Refined: execution across two PRs without archiving after phase 1, the nothing-found case, durations table and iPad scope, default-size comparison through the `ui-evidence` label, and a concrete diff check in Self Validation.
- 2026-12-25: Refined for phase 2 against "Phase 1 Results": concrete fixes in tasks 3–5, the chart rule, the default-size comparison on the VM, and three product decisions left open for the user.

## Phase 1 Results

Taken 2026-12-25 on a Mac VM's iPhone 17 simulator (402 points wide), at `abb7f3d5` plus the new tests. All 86 screenshots were looked at. Numbered screenshots are one screen scrolled down a drag at a time. Every name ends in "at the largest text size". Text passing under a translucent navigation, tab or search bar is normal scrolling and isn't listed.

**Predicted problems**

| Prediction | Real? |
| --- | --- |
| Log meal header clips (A18) | No longer. `MealHeaderTitle` (`LogView.swift`) already puts the energy under the name and time; the Meal Actions menu shows and opens. Nothing to do. |
| Log Again banner clips (A18) | No longer. `ActionBanner` (`Shared/ActionBanner.swift`) already stacks the message over Show Today. The Undo banner is fine too. Nothing to do. |
| Settings rows ("Re-minders", D17) | **Yes.** "Re-minders" hyphenates, and the second line of My Goals, Reminders, Apple Health and Backup & Restore starts under the icon. |
| My Goals taken mid-push (C24) | Fixed by this phase: the form is settled, and the Birth Date row has its own screenshot. |

**Every screenshot**

| Screenshot | Result | View and file |
| --- | --- | --- |
| Log 1–6, Log Again banner (the Log on yesterday) | **Truncated:** the day reads "Yesterd…". **Hyphenated:** the Today button reads "To-day" on two lines. | `DayNavigationBar`, `Log/DayNavigation.swift` |
| Log 1–6, Log today 2 | **Bad wrap:** the energy stays beside the food, so "225 kcal" breaks over two lines and squeezes the name ("Sour-dough Bread", "Large / Flake / Oats"). Nothing is cut off. | `EntryRow`, `Log/LogView.swift` |
| Log 1–6 | **Bad wrap (minor):** the summary's second line starts with the separator, "· 973 kcal left". | `DayCalorieSummaryLine`, `Today/DaySummarySections.swift` |
| Log today 1, 3, 4 | OK: Today, the meal headers, empty meals and Add Food read whole. The pinned day and summary take about 35% of the screen (42% on yesterday): see Product decisions. | `Log/LogView.swift` |
| Meal Actions menu | OK (the system menu scrolls). | – |
| Log Again banner | Banner OK. | `ActionBanner` |
| Add Food 1–4 | **Broken inside words:** with the + and star beside it, "Broccoli, Steamed" reads "Broccoli / , / Steame / d" and "Chicken" reads "Chick-en"; "1 medium · 118 g" takes three lines. Buttons are whole and separate. | `row(_:amount:quickLogs:identifier:)`, `Log/EntryForm.swift` |
| Add Food Undo banner | OK. | `ActionBanner` |
| Add Food search with the keyboard | OK for My Foods; Reference Foods are under the keyboard and scroll. | `Log/EntryForm.swift` |
| Add Food search 1–3 | My Foods OK. Reference Foods: **broken inside words and spilling out of its shape:** the source tag reads "Cana / da" and "USD / A SR / Lega / cy", its letters crossing the capsule's edge; the energy beside it is a narrow column ("105 / kcal / per 1 / medi- / um / (118 / g)"). The worst rows on these screens. | `ReferenceFoodRow` and `ReferenceSourceTag`, `Foods/ReferenceFoods.swift` (also used by Foods' search and Add Ingredient) |
| Amount 1 | **Truncated:** the chosen unit reads "Servi…18 g)". | The Unit `Picker` in `AmountFields`, `Log/EntryForm.swift` |
| Amount 2 | OK. The stepper keeps its system size. | – |
| Amount Unit menu | OK: both units read whole. | – |
| Foods with To Review 1–4 | Food rows OK. To Review rows: **bad wrap:** the photo and then the warning triangle indent the status, so it reads "3 / differ- / ences to / check". The search prompt just fits. | `PendingScanRow`, `Scanning/PendingScansSection.swift` |
| Check Label 1–4 | **Bad wrap (minor):** "Check / the photo" continues under its triangle. The rest is OK. | `CorrectionReview.differenceRow`, `Scanning/PendingScansSection.swift` |
| Check Label outcomes | OK: Apply Scanned Label reads whole. Keep Saved Values is just below the edge, reached but not seen whole. | `CorrectionReview.outcomesSection` |
| Food details 1–5 | OK. "Polyunsatu-rated" and "Monounsatu-rated" hyphenate because the word is wider than the row. **Misaligned (minor):** a sub-nutrient's name is indented and its value under it isn't. | `Foods/FoodDetail.swift` |
| Edit Food 1 | **Truncated:** the brand reads "ONLY PEAN…". | `textField(…)`, `Foods/FoodForm.swift` |
| Edit Food 2 | **Bad wrap (minor):** the barcode breaks as "0681000846 / 65"; every digit shows. | Barcode row, `Scanning/BarcodeSupport.swift` |
| Edit Food 2, 3 | **Misaligned (minor):** Listed In's value is right-aligned but stops short of the edge. | Listed In row, `Scanning/BarcodeSupport.swift` |
| Edit Food 4–10 | OK. | – |
| Scan review 1, 2 | **Truncated:** the scanned name reads "Pineapple Pa…", on the screen meant for checking it. | `textField(…)`, `Foods/FoodForm.swift` |
| Scan review 2, 8, 9 | **Bad wrap (minor):** the Brand and Energy flags continue under their triangle. | `FlagNotes`, `Foods/FoodForm.swift` |
| Scan review 3, 4 | **Bad wrap (minor):** "Enter / Barcode…" continues under its icon. | Barcode row, `Foods/FoodForm.swift` |
| Scan review 5, 6 | OK. | – |
| Scan review 7, 8 | **Hyphenated:** "Com-pare / with / Photos" beside two thumbnails and the chevron. | `ScanPhotosRow`, `Foods/FoodForm.swift` |
| Scan review 10, More Nutrients | OK. | – |
| Weight 1–3 | OK. | – |
| Log Weight 1, 2 | OK: the date, time and note scroll above the number pad. | – |
| Trends Week 1, Month 1 (and 2) | **Bad wrap:** the legend reads "Weigh / -ins". | `WeightCard`'s legend, made of `LegendItem`s, `Trends/TrendCards.swift` |
| Trends 6 Months, Year and All 1 | **Hyphenated:** the legend reads "Week- / ly / aver- / age". | The same |
| Trends Week 2, Month 2, 6 Months 2, Year 2, All 2 | **Overlapping:** the weight chart's value labels touch each other and "kg", and on Year and All are printed over each other. **Truncated:** Week's and Month's dates read "D…", "N…". | `chart` with the fixed `chartHeight` of 200, `Trends/TrendCards.swift` |
| Trends Month 3, 4 (Calories) | **Broken inside words:** the legend reads "Eat / en", "Bu / dg / et", "Dai / ly / Go / al". **Truncated:** every date is only "…". **Overlapping:** the value labels touch. The headline and captions are OK. | `CaloriesCard`, `Trends/TrendCards.swift` |
| Trends Month 4, 5 (Macros) | **Broken inside words:** "Pr / ote / in", "Ca / rb / oh / ydr / ate". **Overlapping and truncated** axis labels as above. **Clipped:** the "≥" marks are cut at both sides and sit on the lines, so they read as slashes. | `MacrosCard`, `Trends/TrendCards.swift` |
| Trends Month 6, 7 | **Broken inside words:** the shares read "27 / %" over "Pr / ot / ei / n" and "C / ar / bo / hy / dr / at / e". | `MacrosCard.shares`, `Trends/TrendCards.swift` |
| Settings root | **Hyphenated and badly wrapped:** see Predicted problems. | `SettingsView` root rows, `Settings/SettingsView.swift` |
| My Goals; weightGoal.result; profile.birthDate; profile.heightCentimetres | OK. | – |
| iCloud Sync problem | **Truncated:** the large title reads "Backup & R…"; the small title is whole after scrolling. The status is OK. | `navigationTitle`, `Settings/SettingsView.swift` |
| iCloud Sync Copy Details | iCloud Sync OK. **Broken inside a word:** the Backup row under it starts "Backu"; the rest is off screen. | `row(…)`, `Settings/DataSettingsSection.swift` |

Nothing was found that can't be reached by scrolling.

**Product decisions, not layout fixes** (no issues opened yet)

- Should the Log's day and calorie summary scroll away at accessibility sizes? Pinned, they leave about half the screen for meals once the tab bar is counted.
- Should Trends' range picker become a menu? The system's segmented control doesn't grow with the text size, so its labels stay small.
- Should a long name in the food form grow to several lines, as Notes does? It would stop the truncation, but changes what Return does in Name and Brand.
- How much should charts say at these sizes: taller charts, or fewer axis labels?

**Not covered:** Foods' search, Quick Calories, the Scan Food camera sheet, the welcome, the recipe editor and import (plan 76), a chosen day in Trends, the Calories and Macros cards of ranges other than Month, and the smaller accessibility sizes.

**Suggested groups for phase 2**

1. Trends (task 05): the legends, shares, axis labels and "≥" marks, all in `TrendCards.swift`. The most broken screen.
2. Rows with side-by-side parts (tasks 03 and 04): `ReferenceFoodRow`, Add Food's rows, the Log's `EntryRow`, `PendingScanRow` and `ScanPhotosRow`. One pattern: stack at accessibility sizes.
3. The Log's day bar and the amount screen's Unit row (task 03).
4. Icon rows (tasks 04 and 05): Settings' root, `FlagNotes`, "Check the photo" and Enter Barcode…. One label style that stacks or drops the icon could serve all of them.
5. The food form's Name and Brand (task 04), after its product decision, and the Backup rows (task 05).

**Decisions made while running phase 1**

- The plan's amount "presets" no longer exist (plan 68 replaced them with the stepper), so the stepper and Unit menu are photographed instead.
- The sample data has no favourites, so the test stars Banana in its details first.
- Tasks 01 and 02 were run directly by one agent, not passed to a second one as the task router suggested.

## Phase 2 Results

Every row of "Phase 1 Results" that wasn't OK, after the fixes. Looked at on a Mac VM's iPhone 17 simulator (402 points wide) at the largest text size.

| Phase 1 problem | After |
| --- | --- |
| Settings rows hyphenate | Fixed: the icon goes, so each title starts at the edge. Stacked icons pushed Backup & Restore and About off the screen. |
| Day bar: "Yesterd…", "To-day" | Fixed: Today is under the day, and both read whole. The bar is no taller than before. |
| Log entries: the energy squeezes the name | Fixed: the energy is under the amount. |
| Summary's second line starts with "·" | Fixed: a line for each figure when both don't fit on one. |
| Add Food's rows break inside words | Fixed: the + and star are under the text. |
| Reference food rows and source tag | Fixed: the tag, then the energy, in a shape that holds two lines. |
| Amount's Unit is cut | Fixed: a menu whose label wraps. |
| To Review status squeezed | Fixed: the photo is above the text. The triangle stays beside the status: above it, "3 differences to check" was cut. |
| Check the photo, field flags, Enter Barcode… | Fixed: the icon is above the text. Add, Edit and Remove Barcode, and the note for a barcode another food has, match. |
| Food details: a sub-nutrient's value isn't indented | Fixed, on Today and the inspectors too (one shared row). |
| Edit Food's brand and the scan review's name are cut | Not changed: waiting for the user (below). |
| A barcode breaks over two lines | Not changed: it's wider than the row, and every digit shows. |
| "Polyunsatu-rated" hyphenates | Not changed: the word is wider than the row. |
| Listed In stops short of the edge | Fixed: leading, as the other rows are. |
| Compare with Photos hyphenates | Fixed: the thumbnails are above it. |
| Trends' legends and macro shares break inside words | Fixed: stacked. |
| Trends' value labels overlap, dates are cut | Fixed: each chart labels its lowest and highest line and its first date, with the unit on the other side. |
| Trends' "≥" marks are cut | Fixed: whole, one a day at most and never on each other. They still cross the lines, because the plot is about 100 points high. |
| Backup & Restore's title is cut | Fixed: the inline title. |
| Backup rows break inside a word | Fixed: the button is under the text. |

**Found while fixing, and fixed:** Trends' weight card with a goal printed "Goal Weight" over the plot, and "Goal Weight 75.0 kg" under it broke over two columns. A chosen day's values were cut at two lines.

**Default size and Mac:** compared with `main`'s screenshots, made on the same Mac VMs. On the iPhone they are pixel for pixel the same, apart from clock times, dates, the commit hash in About and a tiny difference in the Log's toolbar that can't be seen. On the Mac (56 screenshots) they differ only in times, dates, the commit hash, the cursor and focus, and the Log's list sitting 2.5 points lower in one run: `main` itself produces both positions.

**Open for the user**

- Should the Log's day and calorie summary scroll away at accessibility sizes?
- Should Trends' range picker become a menu? Its labels don't grow with the text size.
- Should Name and Brand in the food form grow to several lines? Until then a long name is cut there, also in the scan review.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

Blueprint phases 1–2 are the plan's **phase 1** (one PR, merged alone, no app code). Blueprint phases 3–4 are the plan's **phase 2** (a second PR), started only after phase 1 has merged and `st-refine-plan 81` has rewritten tasks 3–5 from "Phase 1 Results". Don't archive the plan after blueprint phase 2.

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: Larger-text evidence tests] --> 002[Task 02: Record phase 1 results, PR 1]
    002 --> 003[Task 03: Fixes: Log, Add Food, amount]
    002 --> 004[Task 04: Fixes: Foods, food form, scan review, Check Label]
    002 --> 005[Task 05: Fixes: Weight, Trends, Settings]
    003 --> 006[Task 06: Phase 2 evidence and checks]
    004 --> 006
    005 --> 006
```

No cycles.

### ✅ Phase 1: Evidence tests
**Parallel Tasks:**
- ✔️ Task 01: Larger-text evidence tests and the C24 fix

### ✅ Phase 2: Phase 1 results
**Parallel Tasks:**
- ✔️ Task 02: Record phase 1 results and open the phase 1 PR (depends on: 01)

### ✅ Phase 3: Layout fixes
**Parallel Tasks:**
- ✔️ Task 03: Larger-text fixes: Log, Add Food and amount (depends on: 02)
- ✔️ Task 04: Larger-text fixes: Foods, food form, scan review and Check Label (depends on: 02)
- ✔️ Task 05: Larger-text fixes: Weight, Trends and Settings (depends on: 02)

### ✅ Phase 4: Phase 2 evidence
**Parallel Tasks:**
- ✔️ Task 06: Phase 2 evidence and checks (depends on: 03, 04, 05)

### Post-phase Actions
After phase 2: merge PR 1, then refine tasks 3–5 before phase 3. After phase 4: the phase 2 PR, then archive the plan.

### Execution Summary
- Total Phases: 4
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-25

### Results

- Phase 1 (evidence tests, no app change) merged first. Phase 2 fixes the layouts its screenshots showed break: see "Phase 2 Results" for each one.
- `HealthTracker/Shared/LargerTextLayout.swift` holds the shared layouts: a row that stacks, a title with a value, and an icon above its text. They apply only at accessibility text sizes.
- `LargerTextTests` also photographs Trends with a goal and with a day chosen, and `SettingsTests` the Backup rows.

### Code Review

Gate: skipped (no-reviewer-candidate). It doesn't certify this change. A separate agent (Opus) reviewed the diff read-only and found no crash, data loss, or change to the VoiceOver order, the default size or the Mac.

- Fixed from it: the spacing of Trends' "≥" marks, the year on monthly labels, and icons beside Add Barcode and the note for a barcode another food has.
- Tried and put back: the warning triangle above To Review's status, which cut the status.
- Left: an open calendar may close if the text size changes to or from an accessibility size while it's open.

### Noteworthy Events

- Icons above the titles in Settings pushed Backup & Restore off the screen, so the icons go at these sizes instead.
- `testEvidenceLog` failed once: a tap on Previous Day straight after the tab change did nothing. The cause isn't proven. The test now waits a second, and passed in the next run.
- The default-size comparison came from the Mac VMs, so the `ui-evidence` label wasn't needed.

### Necessary follow-ups

- The user's three decisions in "Open for the user".
- Not looked at: a real iPhone, VoiceOver by ear, iPhones 375 points wide ("Yesterday" may hyphenate), the iPad, and the recipe editor, Quick Calories, the welcome and the camera at these sizes.
