---
id: 87
summary: "Make + log food on Today as it does in the Log, with Quick Calories in both; replace the undo banners with a compact one that goes away by itself; keep the Settings button on Today only; say Foods searches all foods; and apply a scanned label in one step"
created: 2026-12-22
---

# Plan: Quicker Logging and Simpler Navigation

## Original Work Order

> Extract the feedback [from a hands-on pass through the app on an iPhone] and pass it through /st-full-workflow, being sure to consider existing issues that may overlap. This may be one or more pull requests. [Nothing recorded, and no wording from it, goes in the public repository, PRs or issues.]

This plan covers logging, navigation and scanning. Plan 86 covers setup, goals, reminders and About. A separate fix covers Trends saying nothing was logged when only today was. The requirements, in this plan's own words:

1. **Today's +** should log a food or quick calories. People think in foods, not in new meals.
2. **Confirmation banners** ("Logged …" with Undo and a close button) don't feel native and stay on screen until closed. If kept, they need to go away by themselves.
3. **Foods' search field** should say it searches all foods, since it covers more than the list below it.
4. **Settings** doesn't need to be on every tab. Today is enough.
5. **Check Label's confirmation** adds nothing: choosing Apply Scanned Label is already the decision. The description at the top of that screen can go too.
6. **Check Label's new serving** shows only its name ("1 package"), so its weight looks as if it wasn't read.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| What happens to the banners? | **User** (2026-12-22): a slim one-line capsule with a plain Undo text button and no close button. It goes away after about 5 seconds, or by swiping it down. It stays while VoiceOver or Switch Control is on, until dismissed. This applies to Add Food, deletes and Log Meal Again, and replaces plan 70's rule that banners never time out. |
| What does + do? | **User** (2026-12-22): the same menu on Today and the Log: Add Food to ‹meal›, Quick Calories…, New Meal…. |
| How is the feedback split? | **User** (2026-12-22): two plans (86 and 87) and one separate fix for Trends. |
| Doesn't Settings on Today only reverse plan 80? | Yes, on purpose: that was a reviewer's suggestion, and this is feedback from using it. Today's Set a Goal, the Daily Goal row and Weight's goal link still open My Goals directly. |
| How do VoiceOver and Switch Control users close a banner with no close button? | **Auto-resolved**: a named "Dismiss" accessibility action and the escape gesture. |
| How do the Mac and larger text differ? | **Auto-resolved**: the Mac shows the same capsule for Add Food and Log Meal Again, without the swipe (deletes have Edit > Undo there). At accessibility text sizes the message wraps, with Undo below it, instead of truncating. |
| How do UI tests avoid racing the timeout? | **Auto-resolved**: under `-ui-testing` banners don't time out unless a launch argument sets a duration, which one test does. |
| Does File > Add Food to ‹Meal›… work on Today? | **Auto-resolved (CLAUDE.md's Mac rule)**: yes. Now that Today's + offers it, the menu command is enabled there too, not only in the Log. **Changed during execution (2026-12-22):** on the Mac only. On iOS, publishing it from Today hung the app in an endless redraw on a switch back to Today, so an iPad’s menu bar offers it in the Log only, as before. |
| Which description goes from Check Label? | **Auto-resolved**: the one under Food saying the label differs and what Apply does. The short notes about large changes, values that weren't read, and labels that can't be compared stay: each says something its section doesn't. |
| Does applying in one step break "the scan review never overwrites without the user's choice"? | No. Apply Scanned Label, beside Keep Saved Values, is that choice, and applying stays one undoable change. |
| Overlapping plans and issues? | Plan 75 (pending) also changes Foods' search prompt; this plan does the prompt and plan 75 keeps the sections and scope row. Plan 81 (pending) photographs the banners; its mention of Dismiss is updated. #342 (quick calories on the watch), #350 (meal menus' hit area) and #337 (shortcuts for Log Weight and New Food) are nearby but separate, and stay open. |
| Backwards compatibility? | None needed: no data, file format or Siri change. |

## Executive Summary

Logging is the thing people do most, and three details get in its way: Today's + opens a form for an empty meal, each log leaves a card over the list until it's closed, and Foods' search looks as if it only filters the list. This plan makes + a menu that starts with food on both screens, makes the confirmation small and brief, and names the search for what it does.

It also removes two things that weren't earning their place: the Settings button on four of the five tabs, and a second confirmation when applying a scanned label. Everything reuses existing parts: the Log's + menu, the shared `ActionBanner`, and `FoodSearchScope.prompt`.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Today's + opens New Meal. The Log's + is Add Food to ‹meal›, New Meal…. | Both are Add Food to ‹meal›, Quick Calories…, New Meal…. | The frequent actions come first, and are the same in both places. |
| File > Add Food to ‹Meal›… works only in the Log. | It works on Today too. | It matches Today's +. |
| Banners have a filled Undo button and a close button, wrap to a card for long names, and never leave. | A one-line capsule with a text Undo button that goes after 5 seconds or on a swipe. | It covers the list, and has to be closed by hand. |
| Foods' search says "Search Foods". | "Search All Foods", as in Add Food. | It also searches Reference Foods. |
| A Settings button on every iPhone and iPad tab. | On Today only. | Less clutter, above all in Foods' full toolbar. |
| Apply Scanned Label asks again, in a dialog. | It applies. | It's already a choice between two buttons, and can be undone. |
| Check Label starts with a paragraph on what Apply does. | No paragraph, unless the label agrees with the saved values. | The buttons say it. |
| New Serving Sizes lists "1 package". | "1 package (64 g)". | The weight was read, but doesn't show. |

### Background

- `HealthTracker/Log/LogView.swift`: `newMealButton`, `addMenu`, `addFoodTarget`, the toolbar, `.focusedSceneValue(\.logAddFood, …)`, `bannerView`. Today is `LogView` with `isToday`.
- `HealthTracker/Shared/ActionBanner.swift` and `UndoBanner.swift`; `HealthTracker/Log/EntryForm.swift` shows Add Food's.
- `HealthTracker/App/RootView.swift`: the Settings toolbar item and sheet. `showSettings` in `HealthTrackerUITests/UITestSupport.swift` already switches to Today when it can't find the button.
- `HealthTracker/Foods/FoodsView.swift` (`.searchable`), `HealthTracker/Foods/FoodSearchScope.swift` (`prompt`).
- `HealthTracker/Scanning/PendingScansSection.swift`: the Check Label sheet.
- `HealthTracker/Onboarding/ScreenTips.swift`: `LogTip` describes +.

## Architectural Approach

```mermaid
graph TD
    M[One + menu for Today and Log] --> T[UI tests and evidence]
    B[ActionBanner: compact, times out] --> T
    N[Settings on Today; Foods prompt] --> T
    C[Check Label: one step, serving weight] --> T
    T --> D[README, ui-text, CLAUDE.md, plans 75 and 81]
```

### One + menu
**Objective**: Put logging first on both screens.

`LogView`'s toolbar uses `addMenu` on Today and in the Log, with Quick Calories… between the two existing items. It opens the existing Quick Calories sheet for the same meal as Add Food (`addFoodTarget`). Today keeps its one tip, on its figures. `logAddFood` is offered on Today as well. `newMealButton` is removed.

### Compact banner
**Objective**: Confirm quietly, with a brief chance to undo.

`ActionBanner` becomes a capsule: symbol, one-line message that truncates in the middle of a long name, and a text button in the accent colour with a 44-point hit area on iOS. It dismisses itself after 5 seconds, counted again for each new banner, and on iOS by a downward swipe. While VoiceOver or Switch Control runs there's no timer; "Dismiss" is an accessibility action. The time limit and its exceptions live in this one view, so every banner behaves the same. A banner's Undo still only undoes its own change.

### Settings and search
**Objective**: One place for Settings, and an honest search field.

`RootView` adds the Settings button only to Today, still at the leading edge, with the one sheet for the window unchanged. Foods uses `FoodSearchScope.prompt`.

### Check Label
**Objective**: One decision, with the evidence for it.

Apply Scanned Label applies at once and closes, through the same undoable edit as today. The dialog, its state and the "differs" description go. New serving sizes show their weight or volume with the app's existing serving formatting.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A timer that outlives its banner** could dismiss the next one.
    - **Mitigation**: tie it to the banner's identity (`.task(id:)`), and test two logs in a row.
- **The swipe against the list or sheet below**: a downward swipe could also drag the Add Food sheet.
    - **Mitigation**: the gesture is on the capsule only, and is tried on the iOS VM.
</details>

<details>
<summary>Implementation Risks</summary>

- **UI tests that press × , `add-meal` on Today, `open-settings` on other tabs or `correction-confirm-apply`** fail.
    - **Mitigation**: each is updated with its change; `SettingsTests`' every-tab test becomes "Today only".
</details>

## Success Criteria

### Primary Success Criteria
1. On Today and in the Log, + offers Add Food to ‹meal›, Quick Calories… and New Meal…, in that order, and each works. File > Add Food to ‹Meal›… works from Today on the Mac.
2. A banner is a single line at standard text sizes, has Undo and no close button, leaves by itself after 5 seconds or on a swipe down, and doesn't time out with VoiceOver or Switch Control on.
3. A second log restarts the time, and Undo reverses only the latest log.
4. The Settings button is on Today only, on iPhone and iPad.
5. Foods' search field reads "Search All Foods".
6. Apply Scanned Label applies without a second question, can be undone, and new serving sizes show their weight or volume.

## Self Validation

1. `scripts/mac-vm/run.sh build` passes without warnings; `ios --changed` and `macos --changed` pass.
2. A UI test with a short banner duration sees the banner appear and leave without a press.
3. `grep -rn "correction-confirm-apply\|add-food-dismiss\|undo-banner-dismiss\|log-again-dismiss" HealthTracker HealthTrackerUITests` finds nothing.
4. Look at screenshots on iPhone and Mac, light and dark: Today's + menu open, Add Food with a banner for a long food name, a delete banner in the Log, Foods with its toolbar and search, Check Label with a new serving; and the banner at an accessibility text size. Sample data: the existing seeds.
5. Attach a short video, or numbered screenshots, of logging a food and the banner leaving.
6. Add the `ui-evidence` label once the code is final for iPad screenshots, re-run CI, and remove it after.

## Documentation

- `README.md`: the + menu, banners, where Settings is, Foods search, and applying a scanned label.
- `docs/ui-text.md`: any entry that quotes changed text.
- `CLAUDE.md`: no rule changes; check that none describes the old behaviour.
- Plan 75 (search prompt done here) and plan 81 (the banner has no Dismiss button).

## Resource Requirements

### Development Skills
SwiftUI, XCUITest.

### Technical Infrastructure
The Mac VMs or CI: nearly all of this is app code that Linux can't build.

## Notes

Not in scope: plan 75's search sections, food detail and Foods toolbar changes; quick calories on the watch (#342); showing scan values differently.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: One + menu] --> 002[Task 002: Compact timed banner]
    002 --> 005[Task 005: Docs]
    003[Task 003: Settings and search prompt] --> 005
    004[Task 004: Check Label in one step] --> 005
```

### ✅ Phase 1: Menu, Navigation and Check Label
**Parallel Tasks:**
- ✔️ Task 001: One + menu for Today and the Log
- ✔️ Task 003: Settings on Today only and the search prompt
- ✔️ Task 004: Check Label in one step

### ✅ Phase 2: Banner
**Parallel Tasks:**
- ✔️ Task 002: Compact banner that goes away (depends on: 001)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 005: Documentation and overlapping plans (depends on: 001, 002, 003, 004)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-22

### Results

- Today and the Log have the same + menu: Add Food to ‹meal›, Quick Calories… and New Meal….
- Confirmation banners are one slim line with a text button. They go after 5 seconds or on a swipe down. With VoiceOver or Switch Control on they're written to stay until dismissed.
- Settings is on Today only on iPhone and iPad. Foods' search says "Search All Foods".
- Apply Scanned Label applies in one step, with Undo in a banner on iOS. New serving sizes show their weight or volume.

### Code Review

Failed: no certified review ran (`no-reviewer-candidate`). See Noteworthy Events.

### Noteworthy Events

- **Review gate.** Result: `kind` skipped, `action` continue, as for plan 86: the reviewer session couldn't write its readiness file, and no other reviewer is installed. (The full JSON line isn't copied: it holds local account details.) A separate agent reviewed the diff read-only before the gate; it doesn't replace it. All four of its findings were fixed: a banner's timer could close the next banner, Apply Scanned Label offered no Undo banner on iOS, a cancelled swipe could leave a banner displaced, and one comment was wrong.
- **A hang.** Publishing the Add Food action from Today on iOS redrew the tabs without end on a switch back to Today. It's published from Today on the Mac only.
- Screenshots showed two flaws, both fixed: the banner's shadow fell on its text, and "Added to today's Breakfast" was cut short.
- `LogDragTests.testDroppedFoodsMoveBetweenMeals` failed once in CI and passed in the run before it on the same app code. The recording shows the list taking the Option-drag's press as a sweep selection, so no drag began. The Mac VMs didn't reproduce it, with or without this change (five runs each). The test now tries that drag once more.
- `assertMinimumHitTarget` now waits for a control's first layout. It failed on the Mac VM without this change too.

### Necessary follow-ups

- On a device: check that banners stay with VoiceOver and with Switch Control on, and that Dismiss closes them.
