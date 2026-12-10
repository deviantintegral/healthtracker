---
id: 54
summary: "Put the Mac's Show/Hide Inspector button above the inspector column while it's open (as in Xcode) and last in the toolbar while it's hidden, pin the iPad's to the trailing edge, and give the Foods favourites filter its own toolbar group after the add-food buttons"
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

The plan was first written in autonomous mode. The user answered the open decisions on 2026-12-06 (interactive refinement). Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| Where does the Mac's inspector button sit while the inspector is open? | User (2026-12-06): above the inspector column, as in Xcode, mirroring the sidebar button above the sidebar. While the inspector is hidden it's the last item at the trailing edge of the main toolbar. There is no fallback layout: if this can't be made to work cleanly, stop and ask the user rather than ship another layout (see Risks). |
| On the Mac, which comes last: the search field or the inspector button? | User (2026-12-06): the inspector button is last, after the search field (Foods), as in Xcode. |
| Where does the favourites filter go? | User (2026-12-06): in its own group after the add-food group (New Food, Scan Barcode, Scan Label, New Recipe, Import Recipe), separated by a `ToolbarSpacer`, as the work order suggested. |
| Does iPad change too? | User (2026-12-06): yes. The iPad's button (`sectionInspector`) uses the standard `.topBarPinnedTrailing` placement (iPadOS 27), which pins it to the trailing edge in its own group. iPhone has no inspector. |
| On iPhone, does the favourites filter stay visible? | User (2026-12-06): yes. It stays in the toolbar; the less-used add buttons (Import Recipe, then New Recipe) go into the overflow menu first when there's no room. |
| Is a search scope ("All / Favourites") a better fit? | Considered and not chosen: scopes show only while searching on iOS, so the filter would be hidden most of the time, and it would change behaviour, not just placement. |
| Does the filter's behaviour change? | Auto-resolved: no. It's the same toggle, help text and `foods-favorites-filter` identifier; only its placement changes. |
| Is backwards compatibility needed? | Auto-resolved: no data change. |
| Which tests are affected? | Auto-resolved: tests find these controls by identifier (`toggle-inspector`, `foods-favorites-filter`), not position. Only one inspector button is shown at a time on the Mac, so `toggle-inspector` stays unique and gate tests don't change. No test class changes, so the PR adds the `ui-evidence` label to retake toolbar screenshots. |

## Executive Summary

On the Mac, the Show/Hide Inspector button sits among each section's own toolbar buttons, so it looks like part of Foods' or the Log's actions. This plan gives it the same treatment as the sidebar button: while the inspector is open, the button sits above the inspector column (as in Xcode); while it's hidden, it's the last toolbar item, after the search field. On iPad it's pinned to the trailing edge with `.topBarPinnedTrailing`. Foods' favourites filter moves out of the add-food buttons into its own group after them, since it filters rather than adds, and stays visible on iPhone.

All of it uses standard SwiftUI toolbar API on macOS 27 and iPadOS 27 (`ToolbarSpacer`, toolbar content inside `.inspector`, `.topBarPinnedTrailing`), with no behaviour change, verified with screenshots on macOS, iPad and iPhone.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Mac's inspector button is a default-placement `ToolbarItem` on `RootView`'s `NavigationSplitView`, grouped with section buttons. | Open: above the inspector column. Hidden: last at the trailing edge, after search. | #167; clarifications rows 1–2. |
| The iPad's inspector button is a default-placement `ToolbarItem` in `SectionInspectorModifier`. | `.topBarPinnedTrailing`, its own group at the trailing edge. | Clarifications row 4. |
| Foods' favourites filter (default placement) is declared before five `.primaryAction` add buttons. | Its own group after the add buttons; still visible on iPhone. | #167; clarifications rows 3 and 5. |

### Background

- `HealthTracker/App/RootView.swift`'s macOS `content` adds the inspector toggle (`toggle-inspector`) to the `NavigationSplitView`'s toolbar; its comment says it's per window because a per-section button "moved about the toolbar as sections changed".
- The inspector column itself is added per section: Foods, Log, Today, Trends and Weight each apply `sectionInspector(isPresented:content:)` inside their `NavigationStack`. `SectionInspectorModifier` (`HealthTracker/Inspector/SectionInspector.swift`) applies `.inspector` on every platform and adds the iPad's toggle under `#if os(iOS)`.
- `HealthTracker/Foods/FoodsView.swift`'s toolbar has the favourites `Toggle` (default placement), then five `.primaryAction` add buttons, then on iOS the Edit button (`.topBarLeading`) and the merge bottom bar. `.searchable` adds the search field.
- Log and Weight also have `.primaryAction` buttons; Today and Trends have none of their own.
- Apple's docs: `.primaryAction` is "the leading edge of the toolbar" on macOS and the trailing edge on iOS, so declaration order alone doesn't decide where items land across placements ([primaryAction](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/primaryaction)). `.topBarPinnedTrailing` (iOS/iPadOS 27, not macOS) "pins the item to the trailing edge of the toolbar" ([topBarPinnedTrailing](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/topbarpinnedtrailing)). Apple's Landmarks sample groups toolbar items with `ToolbarSpacer(.fixed)` between groups, with the inspector's Info button in its own group ([Landmarks toolbars](https://developer.apple.com/documentation/swiftui/landmarks-refining-the-system-provided-glass-effect-in-toolbars)).

## Architectural Approach

```mermaid
flowchart LR
    L[Sidebar button: own group, above sidebar] --- T[Section title and actions]
    T --- A[Foods: add-food group]
    A --- F[Foods: favourites filter, own group]
    F --- S[Search]
    S --- I[Inspector button: last; above the inspector when open]
```

### Inspector Button on the Mac

**Objective**: mirror the sidebar button (clarifications rows 1–2).

- **Open**: in `SectionInspectorModifier`, under `#if os(macOS)`, add a `.toolbar` to the inspector content with the toggle, so macOS shows it above the inspector column. Because every section uses this one modifier, the button is in the same place in every section, which avoids the per-section drift `RootView`'s comment describes.
- **Hidden**: `RootView` keeps its toolbar item but shows it only while `inspectorShown` is false, as the last item after the search field, separated from section items by a `ToolbarSpacer`. Only one of the two buttons exists at a time, so both keep the `toggle-inspector` identifier, label, `sidebar.trailing` symbol and help text, and tests still find exactly one. Update `RootView`'s and `SectionInspector.swift`'s comments to describe the split.
- The search field's position relative to toolbar items isn't set by declaration order. Check in screenshots that the hidden-state button comes after it (row 2); if SwiftUI won't allow that with standard API, stop and ask (see Risks).

### Inspector Button on iPad

**Objective**: its own group at the trailing edge (clarifications row 4).

In `SectionInspectorModifier`'s iOS toolbar, change the toggle's `ToolbarItem` to `placement: .topBarPinnedTrailing`. Keep the label, help text and identifier.

### Favourites Filter

**Objective**: separate filtering from adding (clarifications rows 3 and 5).

In `FoodsView`, give the add buttons and the favourites toggle the same explicit placement, so their order follows declaration: the add buttons as one group, then `ToolbarSpacer(.fixed)`, then the favourites toggle. On iPhone, keep the favourites toggle visible and let Import Recipe, then New Recipe, overflow first, using standard placements (for example a lower-priority placement for those two in compact width only). Same toggle, help text and identifier.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Inspector toolbar placement differs between macOS releases**: Apple Developer Forums thread 795561 reports that items placed with an `.inspector` moved between macOS 26 betas and 26.2 (flush-trailing vs left of the inspector's separator), with no accepted answer ([thread](https://developer.apple.com/forums/thread/795561)).
    - **Mitigation**: compare screenshots with the inspector shown and hidden in every section. If the button can't be put above the inspector, or after the search field, with standard API, or the toolbar jumps badly when toggling, stop and ask the user. Don't ship another layout silently (clarifications row 1).
- **`toggle-inspector` duplicated during the show/hide animation**: tests could briefly see two buttons.
    - **Mitigation**: the existing inspector gate tests on macOS show whether a lookup is ambiguous; if they fail, wait for the column to settle in the test, not a new identifier.
- **iPhone overflow order**: the system decides which items overflow.
    - **Mitigation**: iPhone Foods screenshot; if the filter overflows, adjust placements per the Favourites Filter section.
</details>

## Success Criteria

### Primary Success Criteria

1. On the Mac, in every section (Today, Log, Foods, Trends, Weight): with the inspector open, the inspector button sits above the inspector column; with it hidden, it's the last toolbar item, after Foods' search field, in its own group. Exactly one `toggle-inspector` exists at a time.
2. On iPad (regular width), the inspector button is pinned to the trailing edge in its own group in every section.
3. In Foods, the favourites filter is in its own group after the add-food buttons, still filters the same way, and stays visible on iPhone while Import Recipe and New Recipe overflow first.
4. CI passes with the `ui-evidence` label; screenshots of the Mac toolbar (Today, Log, Foods, Trends, Weight; inspector shown and hidden; light and dark), the iPad toolbar and the iPhone Foods toolbar are in the PR and meet Demo Readiness, using the existing seeded sample data.

## Self Validation

1. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
2. Run the existing macOS and iPad evidence tests for Today, Log, Foods, Trends and Weight with `-only-testing:`, and the iPhone Foods evidence test, and compare the toolbar in each screenshot against Success Criteria 1–3 (inspector shown and hidden, light and dark).
3. Run the existing inspector and favourites gate tests (`toggle-inspector`, `foods-favorites-filter`) on macOS and iOS to confirm behaviour is unchanged.
4. Add the `ui-evidence` label to the PR and embed the screenshots per POST_EXECUTION's "Pull Request UI Evidence".

## Documentation

None needed: the README names the toolbar button but not its position. Update the code comments in `RootView.swift` and `SectionInspector.swift` that say where the Mac's button lives. No AGENTS.md or CLAUDE.md change.

## Resource Requirements

### Development Skills

SwiftUI toolbars on macOS 27 and iPadOS 27 (`ToolbarSpacer`, toolbars inside `.inspector`, `.topBarPinnedTrailing`), Human Interface Guidelines for toolbars.

### Technical Infrastructure

A Mac VM or CI. No new dependencies.

## Integration Strategy

- All inspector toggles keep `toggle-inspector`, and View > Show/Hide Inspector (⌃⌘I, `InspectorCommands`) is untouched.
- The section extension point stays `sectionInspector(isPresented:content:)`; sections don't add their own inspector buttons.
- No schema, backup, HealthCore or HealthStore change. One PR (`Closes: #167`).

## Notes

### Out of Scope

Changing what the toolbar buttons do, adding search scopes, and other sections' toolbars beyond the inspector button.

### Change Log

- 2026-12-06: Created in autonomous mode from #167. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Added the fallback if the button can't move into the inspector toolbar cleanly, iPad scope, why search scopes weren't chosen, and the `ui-evidence` label.
- 2026-12-06: Refined with the user's answers (interactive): inspector button above the inspector when open and last after search when hidden, with no fallback (stop and ask instead); iPad uses `.topBarPinnedTrailing`; favourites in its own group after the add buttons and visible on iPhone. Fixed versions to macOS/iPadOS 27, made toolbar placements explicit, moved the Mac's open-state button into `SectionInspectorModifier` with one `toggle-inspector` at a time, recorded the forum-reported placement risk, added Trends and Weight to validation, and added Integration Strategy.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

The two tasks touch different files and have no dependencies.

### ✅ Phase 1: Toolbar Placement
**Parallel Tasks:**
- ✔️ Task 001: Move the Show/Hide Inspector button (Mac and iPad)
- ✔️ Task 002: Give the Foods favourites filter its own toolbar group

### Post-phase Actions

Code review gate, then POST_EXECUTION (screenshots with the `ui-evidence` label).

### Execution Summary
- Total Phases: 1
- Total Tasks: 2

## Execution Summary

**Status**: ⏸ Halted on the plan's stop-and-ask rule (Mac search field order); iPad and favourites parts done
**Date**: 2026-12-10

### Results
The Mac's Show/Hide Inspector button is in the inspector column's own toolbar while the inspector is open (`SectionInspectorModifier`, macOS only) and in `RootView`'s window toolbar, after a `ToolbarSpacer`, only while it's hidden, so one `toggle-inspector` exists at a time. The iPad's button uses `.topBarPinnedTrailing`. Foods' favourites toggle shares the add buttons' `.primaryAction` placement, in its own group after them on the Mac and before them on iOS (iOS moves a placement's last items into More, so the filter stays visible and Import Recipe, then New Recipe, overflow first). The column's Hide button is added only while the column is shown. The same PR (#278) fixes #208, #209 and #211 in separate commits.

### Noteworthy Events
- The review gate printed: `{"kind":"skipped","reason":"no-reviewer-candidate","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}` (the clean-session Claude harness couldn't write its readiness file without a permission prompt; no other harness is installed). The review is uncertified. An independent subagent reviewed the branch diff instead. Acted on: offline now means connection errors only, the page loader no longer turns a redirect's `unsupportedURL` into "invalid link", and early label-scan failures use the plain message. Not acted on: `ScanFailureReason.recipeMessage` isn't shown by the app, which (as before this change) shows its own import notice for a failed recipe read.
- The review gate ran before POST_EXECUTION's screenshots, so its fixes went into the one push to CI.
- CI's iPad job found the favourites filter in More with it declared last; it now comes first on iOS.
- The Mac showed two inspector buttons while hidden (the column's toolbar item outlived the column); fixed, and `InspectorTests` asserts one.
- On macOS 27 the Foods search field stays at the trailing end, after the inspector button, and `RootView`'s Show Inspector lands at the start of the section's group. `DefaultToolbarItem(kind: .search, placement: .primaryAction)` didn't move the search field. Per the plan, this is asked of the user in PR #278 rather than shipped as is.

### Necessary follow-ups
- The user chooses the Mac layout (PR #278's "Open question"): accept it, move Show Inspector into `SectionInspectorModifier`, or keep the old Mac layout.
- Siri answers still use symbols for weights and other nutrients ("82.4 kg", "54 g"); rule 13 may call for words there too.
