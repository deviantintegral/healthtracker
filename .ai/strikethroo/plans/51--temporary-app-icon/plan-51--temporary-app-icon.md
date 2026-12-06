---
id: 51
summary: "Give the iOS, macOS and watchOS apps a temporary carrot app icon, from a source whose licence allows app icons, since Apple's SF Symbols terms don't"
created: 2026-12-06
---

# Plan: Temporary Carrot App Icon

## Original Work Order

> **#96: Use the SF Symbols Carrot as a temporary app icon**
>
> (No body and no comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Rows marked **Open — needs user** wait on the user; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| May the SF Symbols carrot be used as the app icon? | Auto-resolved from Apple's SF Symbols terms (Human Interface Guidelines, "SF Symbols": symbols, and glyphs substantially or confusingly similar to them, can't be used in app icons, logos or other trademark-related uses) and CLAUDE.md's licence rule ("Any new dependency must be GPLv3-compatible and must not conflict with App Store distribution"): no. Recheck the current SF Symbols licence text before deciding; if Apple has changed it, the work order applies as written. |
| What carrot is used instead? | **Open — needs user.** Recommended (A): an original, simple carrot drawn for this repository as an SVG (a few flat shapes, not traced from SF Symbols or any other icon), committed under the project's own licence. (B) A carrot from an openly licensed set whose licence allows app icons and is GPLv3-compatible (for example Twemoji, CC BY 4.0, credited in README "Data sources and licences" and the app). (C) Keep no icon until a designed one exists, and close #96. Until answered, the plan assumes (A). |
| Which apps get it? | Assumption: all three, iPhone/iPad, Mac and Apple Watch, from the same source. |
| What does it look like? | Assumption, kept simple: an orange carrot with green leaves on a plain light background, with dark and tinted variants where iOS and macOS 26+ ask for them; no text. It's temporary (the issue says so), so no further design work. |
| What file format? | Assumption: one Icon Composer `.icon` file (Xcode 26 and later, for iOS, macOS and watchOS 26+), built from the SVG layers, referenced in `project.yml` by `ASSETCATALOG_COMPILER_APPICON_NAME` for each app target. If XcodeGen can't reference an `.icon` file, fall back to an `AppIcon` set in an asset catalog with a single 1024 px image per variant, exported once from the SVG and committed. |
| Is a new tool needed? | Assumption: no build-time tool. The images are made once and committed; the SVG source is committed next to them so the icon can be redrawn. |
| Is backwards compatibility needed? | Auto-resolved: no data or format change. |
| Does it change the watch's bundle check? (refinement) | Auto-resolved from `.github/scripts/check-app-bundles.sh`: it looks for bundled data files (`.json`, `.bin`), not images; a compiled icon passes. |

## Executive Summary

The apps have no icon, so the Home Screen, Dock and watch show a blank placeholder. #96 asks for the SF Symbols carrot as a stand-in. Apple's SF Symbols terms forbid using symbols in app icons, so this plan uses a carrot whose licence allows it (pending the open question: an original drawing is recommended) and adds it to the iOS, macOS and watchOS apps from one source.

The work is small: an SVG source, one icon file or asset set, and `project.yml` settings, verified in a Mac VM build and with screenshots of the Home Screen, Dock and watch.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No app icon in any target. | A temporary carrot icon on iOS, macOS and watchOS. | #96. |
| — | The icon's source SVG is committed with its licence noted. | CLAUDE.md's licence rule, and to redraw it later. |

### Background

- `project.yml` has no `ASSETCATALOG_COMPILER_APPICON_NAME` and the repository has no asset catalog.
- The SF Symbols restriction is why the work order can't be followed literally; the Open row decides the replacement.

## Architectural Approach

```mermaid
flowchart LR
    S[carrot.svg: original drawing] --> I[AppIcon.icon or AppIcon asset set]
    I --> P[project.yml: APPICON_NAME on iOS, macOS, watch targets]
    P --> B[Built apps show the icon]
```

### Icon Source and Assets

**Objective**: one committed source for every platform.

The SVG goes in `HealthTracker/Resources/AppIcon/` (or next to the `.icon` file) with a short note of its origin and licence. Light, dark and tinted variants follow Apple's current icon guidance; the watch uses the same artwork.

### Project Settings

**Objective**: every app target uses it.

`ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` (or the `.icon` file's name) for the HealthTracker iOS and macOS targets and the watch target, with the file added to each target's sources in `project.yml`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **XcodeGen and `.icon` files**: support may be missing in the installed XcodeGen.
    - **Mitigation**: the asset catalog fallback above.
- **An asset-catalog warning fails CI**: missing variants or sizes warn.
    - **Mitigation**: `scripts/mac-vm/run.sh build` before pushing; fill every slot the catalog asks for.
</details>

<details>
<summary>Licence Risks</summary>

- **Using artwork the project may not use**: SF Symbols, or a set with an incompatible licence.
    - **Mitigation**: the Open row; the PR states the icon's origin and licence, and README "Data sources and licences" credits it if (B) is chosen.
</details>

## Success Criteria

### Primary Success Criteria

1. The iPhone/iPad, Mac and watch apps show the carrot icon (Home Screen, Dock, Finder, Settings, the watch's app grid), in light, dark and tinted appearances where the system offers them.
2. The icon is not an SF Symbol or derived from one, and its origin and licence are recorded next to the source.
3. CI's build warnings check passes.
4. Screenshots of the iOS Home Screen (light, dark, tinted), the Mac Dock and Finder, and the watch's app grid are in the PR.

## Self Validation

1. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
2. On the Mac VM, confirm the built iOS and macOS apps contain the compiled icon (`Assets.car` lists `AppIcon` via `xcrun assetutil --info`, or the `.icon` output), and the embedded watch app does too.
3. Install the iOS app on a simulator and screenshot the Home Screen with `xcrun simctl io booted screenshot` in light, dark and tinted modes; launch the Mac app and screenshot the Dock; screenshot the watch simulator's app grid if a watch runtime is installed, or say it's unverified.
4. Open the source SVG and confirm it's a simple original drawing (or the chosen licensed set's file) with its note.

## Documentation

- README.md: a line under "Data sources and licences" (or a new "App icon" note) saying the icon is temporary, its origin and licence.
- CLAUDE.md: no change.

## Resource Requirements

### Development Skills

Simple vector drawing, Xcode app icon formats (Icon Composer or asset catalogs), XcodeGen.

### Technical Infrastructure

A vector editor or hand-written SVG; Xcode 26+ (Icon Composer) on the Mac VM. No new dependencies in the build.

## Notes

### Out of Scope

A final designed icon, alternate icons, and in-app artwork.

## Change Log

- 2026-12-06: Created in autonomous mode from #96. Found that Apple's SF Symbols terms forbid app icons; one Open row (which carrot to use).
- 2026-12-06: Refined (autonomous baseline review). Added the `.icon` fallback, asset-catalog warnings, the bundle check, and the licence note next to the source.
