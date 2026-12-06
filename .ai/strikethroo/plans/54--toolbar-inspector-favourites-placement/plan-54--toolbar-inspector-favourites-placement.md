---
id: 54
summary: "Pin the Show/Hide Inspector button to the trailing edge of the toolbar in its own group, mirroring the sidebar button, and give the Foods favourites filter its own toolbar group apart from the add-food buttons"
created: 2026-12-06
---

# Plan: Toolbar Placement for the Inspector Button and Favourites Filter

## Original Work Order

> **#167: Move right-hand inspector button to be more like the left-hand one**
>
> It's odd to have it in this toolbar.
>
> (A screenshot of the Mac window's toolbar, 965 × 77 px.)
>
> Also, let's move the favourites filter button somehow. The other buttons are all about adding foods, so perhaps it's it's on the right side of the toolbar? in it's own group? We don't need anything bespoke here, just best practices.

(No comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| What does "like the left-hand one" mean? | Assumption, from the screenshot (the Mac toolbar) and macOS 26 conventions (Mail, Notes, Finder): the sidebar button sits alone in its own glass group at the leading edge, above the sidebar. The inspector button should mirror it: alone in its own group, pinned to the trailing edge, above the inspector column when it's shown. Today it's an ordinary `ToolbarItem` in `RootView`, so it groups with each section's buttons. |
| How is that done without anything bespoke? | Assumption, using standard SwiftUI toolbar API on macOS 26: a `ToolbarSpacer(.flexible)` before it so it can't join the section's group, and, when the inspector is shown, placing the button in the inspector's own toolbar (`.inspector` content's `.toolbar`), which macOS shows above the inspector column, as Xcode and Keynote do. When hidden, it stays at the trailing edge. If SwiftUI can't move it between those two places without the toolbar jumping, the trailing spacer-separated group alone is enough. |
| Does iPad change too? | Assumption: yes, where the same grouping applies. iPad already gives each section its own inspector button (`sectionInspector`); it gets the same trailing, separate group. iPhone has no inspector. |
| Where does the favourites filter go? | From the work order ("on the right side of the toolbar? in its own group?") and Apple's guidance that a toolbar groups related controls: in its own group, separated by a `ToolbarSpacer` from the add-food group (New Food, Scan Barcode, Scan Label, New Recipe, Import Recipe), on the trailing side after it, before the search field and inspector button. On iPhone, where the toolbar is narrow, the same order applies; the system moves overflow into its menu. |
| Is a search scope ("All / Favourites") a better fit? | Considered and not chosen: scopes show only while searching on iOS, so the filter would be hidden most of the time, and it would change behaviour, not just placement. Not bespoke either way, but a toolbar group keeps today's behaviour. |
| Does the filter's behaviour change? | Auto-resolved: no. It's the same toggle, help text and `foods-favorites-filter` identifier; only its placement changes. |
| Is backwards compatibility needed? | Auto-resolved: no data change. |
| Which tests are affected? (refinement) | Auto-resolved: tests find these controls by identifier (`toggle-inspector`, `foods-favorites-filter`), not position, so gate tests don't change. No test class changes, so the PR adds the `ui-evidence` label to retake toolbar screenshots. |

## Executive Summary

On the Mac, the Show/Hide Inspector button sits among each section's own toolbar buttons, so it looks like part of Foods' or the Log's actions. This plan gives it the same treatment as the sidebar button: alone in its own group at the trailing edge (above the inspector when it's open). It also moves Foods' favourites filter out of the add-food buttons into its own group on the trailing side, since it filters rather than adds.

Both are placement changes with standard SwiftUI toolbar API (`ToolbarSpacer`, inspector toolbars), with no behaviour change, verified with screenshots on macOS and iPad.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The inspector button is an ordinary toolbar item in `RootView`, grouped with section buttons. | It's alone in a trailing group, above the inspector when shown. | #167: like the sidebar button. |
| Foods' favourites filter shares the toolbar with the add-food buttons. | It's in its own group on the trailing side. | #167: the others all add foods. |

### Background

- `RootView`'s macOS `content` adds the inspector toggle (`toggle-inspector`); the comment explains it's per window because a per-section button moved as sections changed.
- `FoodsView`'s toolbar has the favourites `Toggle` then five `.primaryAction` add buttons.
- `HealthTracker/Inspector/SectionInspector.swift` adds the inspector column and, on iPad, its button.

## Architectural Approach

```mermaid
flowchart LR
    L[Sidebar button: own group, leading] --- T[Section title and actions]
    T --- F[Foods: favourites filter, own group]
    F --- S[Search]
    S --- I[Inspector button: own group, trailing]
```

### Inspector Button

**Objective**: mirror the sidebar button.

In `RootView` (macOS) and `SectionInspector` (iPad), put a flexible `ToolbarSpacer` before the toggle so it forms its own trailing group, and, where supported, show it in the inspector's toolbar while the inspector is open. Keep the label, help text and identifier.

### Favourites Filter

**Objective**: separate filtering from adding.

In `FoodsView`, place the add buttons first as one group, then a `ToolbarSpacer`, then the favourites toggle in its own group. Same toggle and identifier.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Toolbar items jump when the inspector opens**: moving the button between toolbars can animate oddly.
    - **Mitigation**: the fallback in the clarifications (trailing group only); compare screenshots with the inspector shown and hidden.
- **`ToolbarSpacer` on iPad and iPhone**: spacing may differ by size class.
    - **Mitigation**: screenshots on iPhone, iPad (regular and compact) and Mac.
</details>

## Success Criteria

### Primary Success Criteria

1. On the Mac, the inspector button is alone in its own group at the trailing edge of every section's toolbar (and above the inspector when it's open), mirroring the sidebar button.
2. On iPad, the inspector button is likewise in its own trailing group.
3. In Foods, the favourites filter is in its own group on the trailing side, apart from the add-food buttons, and still filters the same way.
4. CI passes with the `ui-evidence` label; screenshots of the Mac toolbar (Today, Log, Foods; inspector shown and hidden; light and dark), the iPad toolbar and the iPhone Foods toolbar are in the PR and meet Demo Readiness.

## Self Validation

1. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
2. Run the existing macOS and iPad evidence tests for Today, Log and Foods with `-only-testing:` and compare the toolbar in each screenshot against Success Criteria 1–3.
3. Run the existing inspector and favourites gate tests (`toggle-inspector`, `foods-favorites-filter`) on macOS and iOS to confirm behaviour is unchanged.
4. Add the `ui-evidence` label to the PR.

## Documentation

None needed: the README names the toolbar button but not its position.

## Resource Requirements

### Development Skills

SwiftUI toolbars on macOS 26 and iPadOS 26 (`ToolbarSpacer`, inspector toolbars), Human Interface Guidelines for toolbars.

### Technical Infrastructure

A Mac VM or CI. No new dependencies.

## Notes

### Out of Scope

Changing what the toolbar buttons do, adding search scopes, and other sections' toolbars beyond the inspector button.

## Change Log

- 2026-12-06: Created in autonomous mode from #167. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Added the fallback if the button can't move into the inspector toolbar cleanly, iPad scope, why search scopes weren't chosen, and the `ui-evidence` label.
