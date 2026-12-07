---
id: 53
summary: "Replace the scalemass symbol used for body weight (Weight section, Trends weight card, Log Weight shortcut, Fresh Start) with the friendlier figure.arms.open SF Symbol"
created: 2026-12-06
---

# Plan: Friendlier Weight Icon

## Original Work Order

> **#113: Replace the weight icon with something friendly**
>
> (No body and no comments.)

## Plan Clarifications

The plan was written in autonomous mode, then refined with the user on 2026-12-06. Each row says where its answer came from; none is open.

| Question | Answer |
| --- | --- |
| Which symbol replaces `scalemass`? | **User (2026-12-06): `figure.arms.open`**, a person standing with both arms spread wide, which reads as "you" and is the most literally friendly option. Offered: `figure.arms.open` (recommended); `figure` (a plain standing person, Apple Health's Body Measurements symbol); `gauge.with.needle` (a dial like an old bathroom scale's); `heart.text.square` (a heart on a record card, which clashes with the heart on Connect Apple Health). The first draft's `chart.line.downtrend.xyaxis` was dropped: it assumes the user wants to lose weight and looks like Trends' `chart.xyaxis.line`. |
| Where does the weight icon appear? | Auto-resolved from the code. Three literals change: `AppSection.weight.systemImage` (`HealthTracker/App/AppSection.swift:29`), the Log Weight App Shortcut's `systemImageName` (`HealthTracker/Siri/HealthShortcuts.swift:25`, in the app, not the HealthIntents package), and Fresh Start's "Weights you entered" row (`HealthTracker/Backup/FreshStartSheet.swift:81`). Through `AppSection.weight.systemImage` the change also reaches the iOS tab bar, the iPad and Mac sidebars (`RootView`), the Weight section's "No Weights" empty state (`WeightView.swift:43`), and the Trends weight card's header and its "No Weights" and "No Recent Weights" empty states (`TrendCards.swift:218, 221, 230`). Those need no edit. |
| Does the recipe editor's Edit Amount… change? | Auto-resolved: no. There `scalemass` means an amount (weighing an ingredient), not body weight (`RecipeEditor.swift:269`). |
| Must the symbol exist on every platform version? | Auto-resolved: `figure.arms.open` dates from SF Symbols 4 or 5 (iOS 16–17 era), well before the iOS and macOS 27 targets. The watch app (watchOS 26) shows no weight icon, and HealthIntents doesn't use it. |
| Is backwards compatibility needed? | Auto-resolved: no data or format change. Siri's shortcut icon updates with the app. |
| Do UI tests depend on the symbol? | Auto-resolved: no test references `scalemass`; tests find sections by `section-weight`. No test class changes, so the PR adds the `ui-evidence` label for CI to retake screenshots. |

## Executive Summary

The app shows body weight with a lab scale and mass (`scalemass`), which reads as clinical. This plan swaps it for `figure.arms.open`, a person with open arms (the user's choice, see Plan Clarifications), everywhere it means body weight: the tab bar and sidebars, the Weight and Trends empty states, the Trends weight card, the Log Weight shortcut in Shortcuts and Spotlight, and Fresh Start's list. The recipe editor keeps the scale for ingredient amounts.

It's a three-line change, checked with a Mac VM build and screenshots of the navigation, Trends and Fresh Start.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Body weight uses `scalemass` in navigation, the Weight and Trends empty states, the Trends weight card, the Log Weight shortcut and Fresh Start. | All of them use `figure.arms.open`. | #113; user's choice. |
| The recipe editor's Edit Amount… uses `scalemass`. | Unchanged. | It means weighing an amount there. |

### Background

Three places name the symbol directly: `HealthTracker/App/AppSection.swift`, `HealthTracker/Siri/HealthShortcuts.swift` and `HealthTracker/Backup/FreshStartSheet.swift`. `RootView`, `WeightView` and `TrendCards` read `AppSection.weight.systemImage`, so they follow the first.

## Architectural Approach

```mermaid
flowchart LR
    S["figure.arms.open"] --> A[AppSection.weight.systemImage]
    A --> N[Tab bar and sidebars]
    A --> W[Weight empty state]
    A --> T[Trends weight card and empty states]
    S --> H[Log Weight App Shortcut]
    S --> F[Fresh Start row]
```

### Symbol Change

**Objective**: one friendly symbol for body weight.

Change the three literals to `"figure.arms.open"`. No shared constant is added: three literal uses, each clear in place.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A symbol name typo or missing symbol**: the build doesn't check symbol names, and a missing symbol renders blank.
    - **Mitigation**: screenshots on iOS and macOS show it renders in each place listed under Success Criteria.
- **The Shortcuts tile isn't covered by UI tests.**
    - **Mitigation**: the PR body lists the Log Weight shortcut's icon as unverified unless checked by hand on a Mac.
</details>

## Success Criteria

### Primary Success Criteria

1. The iOS tab bar, the iPad and Mac sidebars, the Weight "No Weights" empty state, the Trends weight card and its empty states, the Log Weight shortcut and Fresh Start's weight row show `figure.arms.open`; the recipe editor's Edit Amount… keeps the scale.
2. CI passes, with the `ui-evidence` label so the evidence screenshots are retaken.
3. The PR has screenshots, light and dark, of the iPhone tab bar, the iPad sidebar, the Mac sidebar, the Trends weight card, and Fresh Start's confirmation sheet.

## Self Validation

1. `grep -rn scalemass HealthTracker` shows only `RecipeEditor.swift`; `grep -rn figure.arms.open HealthTracker` shows `AppSection.swift`, `HealthShortcuts.swift` and `FreshStartSheet.swift`.
2. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
3. On iOS and macOS, run these tests with `-only-testing:` and check the weight icon in their screenshots:
    - `HealthTrackerUITests/TrendsTests/testTrendsWithSampleDataLight` and `testEvidenceTrendsWithSampleDataDark` (the tab bar or sidebar, and the Trends weight card).
    - `HealthTrackerUITests/BackupUITests/testFreshStartAndRestorePreviousData` ("Fresh Start 2, confirmation" shows the "Weights you entered" row).
    - On iOS, `HealthTrackerUITests/TodayTests/testEvidenceLargeTextAndDarkModeScreenshots` (the tab bar at a large text size).
4. Add the `ui-evidence` label to the PR so CI retakes the evidence screenshots, including the iPad job.
5. In the PR body, mark as unverified any place no screenshot shows (the Log Weight tile in Shortcuts and Spotlight, and any empty state not captured).

## Documentation

None needed: the README and AGENTS.md/CLAUDE.md don't describe the icon.

## Resource Requirements

### Development Skills

SF Symbols, SwiftUI.

### Technical Infrastructure

A Mac VM or CI. No new dependencies.

## Integration Strategy

No integration work: the change is three string literals in the app target. HealthCore, HealthStore, HealthIntents and the watch app are untouched, and there's no data, sync or backup change.

## Notes

### Out of Scope

A custom-drawn icon, changing other sections' icons, and the recipe editor's Edit Amount… icon.

## Change Log

- 2026-12-06: Created in autonomous mode from #113. One Open row (which symbol).
- 2026-12-06: Refined (autonomous baseline review). Kept the recipe editor's scale (an amount, not body weight), and added the `ui-evidence` label since no test class changes.
- 2026-12-06: Refined with the user's answers (interactive). The user chose `figure.arms.open`. Listed every place the icon appears, including the Weight and Trends empty states and the Trends weight card, which follow `AppSection`. Named real tests for Self Validation, gave `HealthShortcuts.swift`'s path in the app, and added Integration Strategy.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Symbol Change
**Parallel Tasks:**
- ✔️ Task 001: Swap the body-weight symbol to `figure.arms.open`

### Post-phase Actions

### Execution Summary
- Total Phases: 1
- Total Tasks: 1

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-07

### Results
`scalemass` became `figure.arms.open` in the three places it means body weight: `AppSection.weight.systemImage`, the Log Weight App Shortcut and Fresh Start's "Weights you entered" row. Through `AppSection` the icon also reaches the tab bar, sidebars, the Weight and Trends empty states and the Trends weight card. The recipe editor's Edit Amount… keeps `scalemass`. `grep` confirms both Self Validation checks, the Mac VM `build` job reported no warnings on macOS and iPhone, and HealthCore's `swift test` passed (362 tests).

### Noteworthy Events
- Code review gate JSON line, verbatim:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}`
  (The reviewer couldn't write its readiness file, as expected in this environment; the stderr/stdout detail is trimmed here.)
- Independent review instead: a fresh general-purpose subagent reviewed `git diff origin/main...HEAD`. It found no issues: every body-weight icon is covered (HealthIntents, the watch app, Today, Settings, menus, docs and UI tests have none), and each use has a text title for VoiceOver. Nothing to fix or ignore.
- No new test: the change is three static SF Symbol names, checked by screenshots.

### Necessary follow-ups
- The Log Weight tile in Shortcuts and Spotlight isn't covered by any UI test; check it by hand on a device.
