---
id: 53
summary: "Replace the scalemass symbol used for the Weight section and Log Weight shortcut with a friendlier SF Symbol"
created: 2026-12-06
---

# Plan: Friendlier Weight Icon

## Original Work Order

> **#113: Replace the weight icon with something friendly**
>
> (No body and no comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Rows marked **Open — needs user** wait on the user; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| Which symbol replaces `scalemass`? | **Open — needs user.** It's a matter of taste. Recommended (A): `figure` (a standing person), as Apple Health uses a figure for Body Measurements, so it reads as "your body" rather than "a weight to lift". Alternatives: (B) `heart.text.square`; (C) `chart.line.downtrend.xyaxis`, which collides in feel with Trends' `chart.xyaxis.line`; (D) `gauge.with.needle`. All are SF Symbols used as symbols inside the app, which their terms allow (unlike app icons, see plan 51). Until answered, the plan assumes (A). |
| Where does the weight icon appear? | Auto-resolved from the code: `AppSection.weight.systemImage` (the iOS tab bar, the iPad sidebar, the Mac sidebar), the Log Weight App Shortcut (`HealthShortcuts`, `systemImageName`), and Fresh Start's "Weights you entered" row (`FreshStartSheet`). All three change. |
| Does the recipe editor's Edit Amount… change? | Auto-resolved: no. There `scalemass` means an amount (weighing an ingredient), not body weight. |
| Must the symbol exist on every platform version? | Auto-resolved from the deployment targets (iOS and macOS 27, watchOS 26): the chosen symbol must exist in SF Symbols for those versions; all the options do. The watch app shows no weight icon. |
| Is backwards compatibility needed? | Auto-resolved: no data or format change. Siri's shortcut icon updates with the app. |
| Do UI tests depend on the symbol? (refinement) | Auto-resolved: no test references `scalemass`; tests find sections by `section-weight`. The Weight tab's screenshots change, so the PR adds the `ui-evidence` label (no test class changes). |

## Executive Summary

The Weight section's icon is a lab scale with a mass (`scalemass`), which reads as clinical. This plan swaps it for a friendlier SF Symbol (recommended: a standing figure, as Apple Health uses for body measurements) everywhere it means body weight: the tab bar and sidebars, the Log Weight shortcut in Shortcuts and Spotlight, and Fresh Start's list. The recipe editor keeps the scale for ingredient amounts.

It's a three-line change, verified by a Mac VM build and screenshots of the tab bar and sidebars.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Weight uses `scalemass` in navigation, Shortcuts and Fresh Start. | It uses the chosen friendlier symbol. | #113. |
| The recipe editor's Edit Amount… uses `scalemass`. | Unchanged. | It means weighing an amount there. |

### Background

`AppSection.systemImage` (`HealthTracker/App/AppSection.swift`), `HealthShortcuts.swift`, and `FreshStartSheet.swift` each name the symbol directly.

## Architectural Approach

```mermaid
flowchart LR
    S[Chosen symbol] --> A[AppSection.weight]
    S --> H[Log Weight App Shortcut]
    S --> F[Fresh Start row]
```

### Symbol Change

**Objective**: one symbol for body weight.

Change the three uses to the chosen symbol. No shared constant is added (three literal uses, each clear in place).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A symbol missing on a platform**: the build doesn't check symbol names.
    - **Mitigation**: screenshots on iOS and macOS show it renders.
</details>

## Success Criteria

### Primary Success Criteria

1. The iOS tab bar, the iPad and Mac sidebars, the Log Weight shortcut and Fresh Start's weight row show the new symbol; the recipe editor's Edit Amount… keeps the scale.
2. CI passes, with the `ui-evidence` label so the navigation screenshots are retaken.
3. Screenshots of the iPhone tab bar, the iPad sidebar and the Mac sidebar, light and dark, are in the PR.

## Self Validation

1. `grep -rn scalemass HealthTracker` shows only the recipe editor.
2. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
3. Run an existing navigation evidence test with `-only-testing:` on iOS and macOS and check the Weight item's icon in its screenshots; add the `ui-evidence` label to the PR so CI retakes them.

## Documentation

None needed: the README doesn't describe the icon.

## Resource Requirements

### Development Skills

SF Symbols, SwiftUI.

### Technical Infrastructure

The SF Symbols app (optional) to compare options; a Mac VM or CI. No new dependencies.

## Notes

### Out of Scope

A custom-drawn icon, and changing other sections' icons.

## Change Log

- 2026-12-06: Created in autonomous mode from #113. One Open row (which symbol).
- 2026-12-06: Refined (autonomous baseline review). Kept the recipe editor's scale (an amount, not body weight), and added the `ui-evidence` label since no test class changes.
