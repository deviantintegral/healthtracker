---
id: 51
summary: "Give the iOS, macOS and watchOS apps a temporary carrot app icon, an original drawing rather than the SF Symbols carrot, which Apple's terms don't allow in app icons"
created: 2026-12-06
---

# Plan: Temporary Carrot App Icon

## Original Work Order

> **#96: Use the SF Symbols Carrot as a temporary app icon**
>
> (No body and no comments.)

## Plan Clarifications

The plan was first written in autonomous mode, then refined with the user on 2026-12-06. Rows marked **User (2026-12-06)** are the user's answers; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| May the SF Symbols carrot be used as the app icon? | Auto-resolved from Apple's Human Interface Guidelines, "SF Symbols" (https://developer.apple.com/design/human-interface-guidelines/sf-symbols): "Be sure to understand the terms and conditions for using SF Symbols, including the prohibition against using symbols — or images that are confusingly similar — in app icons, logos, or any other trademarked use." With CLAUDE.md's licence rule, the answer is no. |
| What carrot is used instead? | **User (2026-12-06):** a simple original drawing made for this repository as an SVG (a few flat shapes), committed under the project's own licence. It must not copy or trace the SF Symbols carrot's shape (or any other icon's), since images "confusingly similar" to a symbol are also prohibited. |
| Which apps get it? | **User (2026-12-06):** the same icon on iPhone/iPad, Mac and Apple Watch, from one source. |
| What does it look like? | Assumption, kept simple: an orange carrot with green leaves on a plain light background; no text. It's temporary (the issue says so), so no further design work. Dark, tinted and clear appearances come from the `.icon` file. |
| What file format? | Auto-resolved: one Icon Composer `.icon` file, which XcodeGen supports since 2.45.1 ("Added built in `.icon` folder support for IconComposer #1600"; CI and the Mac VMs install the current XcodeGen with Homebrew). Each app target sets `ASSETCATALOG_COMPILER_APPICON_NAME` to the file's name without `.icon`. Fallback only if the Mac VM build fails with the `.icon` file (for example Xcode's "Could not locate icontool" error): an `AppIcon` set in an asset catalog with a 1024 px image per appearance, exported once from the SVG and committed. |
| Is a new tool needed? | Assumption: no build-time tool. The `.icon` file (or images) is made once and committed; the SVG source is committed next to it so the icon can be redrawn. |
| Is backwards compatibility needed? | Auto-resolved: no data or format change. |
| Does it change the watch's bundle check? (refinement) | Auto-resolved from `.github/scripts/check-app-bundles.sh`: it looks for `HealthCore_*.bundle`, `ReferenceFoods.json` and `Barcodes-*`; a compiled icon (in `Assets.car`) matches none of them. |

## Executive Summary

The apps have no icon, so the Home Screen, Dock and watch show a blank placeholder. #96 asks for the SF Symbols carrot as a stand-in. Apple's terms forbid SF Symbols, and images confusingly similar to them, in app icons, so this plan uses a simple original carrot drawing (see Plan Clarifications) and adds it to the iPhone/iPad, Mac and Apple Watch apps from one source.

The work is small: an SVG source, one Icon Composer `.icon` file, and `project.yml` settings, verified in a Mac VM build and with screenshots of the Home Screen, Dock and watch.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No app icon in any target. | A temporary carrot icon on iOS, macOS and watchOS. | #96; the user's answer on which apps. |
| — | The icon's source SVG is committed with a note that it's an original drawing under the project's licence. | CLAUDE.md's licence rule, and to redraw it later. |

### Background

- `project.yml` has no `ASSETCATALOG_COMPILER_APPICON_NAME`, and the repository has no asset catalog or `.icon` file.
- Deployment targets are iOS 27.0, macOS 27.0 and watchOS 26.0, all of which take an Icon Composer `.icon` file (Xcode 26 or later).
- The SF Symbols restriction is why the work order can't be followed literally; the user chose an original drawing instead.

## Architectural Approach

```mermaid
flowchart LR
    S[carrot.svg: original drawing] --> I[AppIcon.icon: Icon Composer layers]
    I --> P[project.yml: APPICON_NAME on iOS/macOS and watch targets]
    P --> B[Built apps show the icon]
    I -. only if the .icon build fails .-> F[AppIcon asset set fallback]
    F -.-> P
```

### Icon Source

**Objective**: one committed, original source for every platform.

A hand-made SVG of a few flat shapes (carrot body, leaves), not traced from SF Symbols or any other icon, goes in `HealthTracker/Resources/AppIcon/` next to the `.icon` file, with a short note of its origin (drawn for this repository) and licence (the project's own). The carrot and leaves are separate layers so Icon Composer can render its appearances.

### Icon File and Project Settings

**Objective**: every app target uses the same icon.

- One `AppIcon.icon` built in Icon Composer from the SVG layers on a plain light background. Icon Composer produces the default, dark, tinted and clear appearances from the one file, so there are no per-variant images to fill in.
- `project.yml`: add the `.icon` file to the sources of the HealthTracker target (iOS and macOS) and the HealthTrackerWatch target, and set `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` on each. Then `xcodegen generate`.
- Fallback, only if the Mac VM build fails with the `.icon` file: an asset catalog `AppIcon` set with a single 1024 px image per appearance (default, dark, tinted) exported once from the SVG and committed, with the same setting.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Xcode can't build the `.icon` file**: developers report errors such as "Could not locate icontool" in some Xcode versions.
    - **Mitigation**: `scripts/mac-vm/run.sh build` before pushing; use the asset catalog fallback only if it fails.
- **An asset-catalog warning fails CI** (fallback route only): missing appearances or sizes warn.
    - **Mitigation**: fill every slot the catalog asks for, and run `scripts/mac-vm/run.sh build`.
- **An older XcodeGen** ignores the `.icon` file.
    - **Mitigation**: needs 2.45.1 or later; CI and the VMs install the current release with Homebrew. Check `xcodegen --version` in the VM build log.
</details>

<details>
<summary>Licence Risks</summary>

- **Artwork the project may not use**: the SF Symbols carrot, or a drawing confusingly similar to it.
    - **Mitigation**: draw from simple shapes without referencing the SF Symbols carrot; the PR states the icon's origin and licence, and the note next to the SVG records them.
</details>

## Success Criteria

### Primary Success Criteria

1. The iPhone/iPad, Mac and Apple Watch apps show the carrot icon (Home Screen, Dock, Finder, Settings, the watch's app grid), in light, dark and tinted appearances where the system offers them.
2. The icon is an original drawing, not an SF Symbol or derived from one, and its origin and licence are recorded next to the source.
3. CI's build warnings check passes.
4. Screenshots of the iOS Home Screen (light, dark, tinted), the Mac Dock and Finder, and the watch's app grid (or a note that it's unverified) are in the PR.

## Self Validation

1. Run `scripts/mac-vm/run.sh build` and confirm no warnings, and that the log shows XcodeGen 2.45.1 or later.
2. On the Mac VM, confirm the built iOS and macOS apps contain the compiled icon (`xcrun assetutil --info` on `Assets.car` lists `AppIcon`), and the embedded watch app does too.
3. Install the iOS app on a simulator and screenshot the Home Screen with `xcrun simctl io booted screenshot` in light, dark and tinted modes; launch the Mac app and screenshot the Dock and Finder; screenshot the watch simulator's app grid if a watch runtime is installed, or say it's unverified.
4. Open the source SVG and confirm it's a simple original drawing with its origin and licence note.

The icon is outside the app's screens, so no XCUITest evidence test is needed; the simulator screenshots above go in the PR per POST_EXECUTION's "Pull Request UI Evidence".

## Documentation

- README.md: a short "App icon" note saying the icon is temporary and an original drawing under the project's licence. Not a row in "Data sources and licences", which covers data.
- CLAUDE.md / AGENTS.md: no change.

## Resource Requirements

### Development Skills

Simple vector drawing, Icon Composer, XcodeGen.

### Technical Infrastructure

A vector editor or hand-written SVG; Xcode 26 or later with Icon Composer on the Mac VM; XcodeGen 2.45.1 or later. No new dependencies in the build.

## Integration Strategy

The icon touches only `project.yml` and new files under `HealthTracker/Resources/AppIcon/`. The watch app gets the same `.icon` file through its own target's sources and stays free of data files, so `.github/scripts/check-app-bundles.sh` still passes. A designed icon later replaces the `.icon` file in place, with no setting change.

## Notes

### Out of Scope

A final designed icon, alternate icons, and in-app artwork.

## Change Log

- 2026-12-06: Created in autonomous mode from #96. Found that Apple's SF Symbols terms forbid app icons; one Open row (which carrot to use).
- 2026-12-06: Refined (autonomous baseline review). Added the `.icon` fallback, asset-catalog warnings, the bundle check, and the licence note next to the source.
- 2026-12-06: Refined with the user's answers (interactive): an original carrot drawing on iPhone/iPad, Mac and Apple Watch. Quoted Apple's HIG on SF Symbols in app icons; made the `.icon` file the main route (XcodeGen 2.45.1+) with the asset catalog only as a fallback; noted that appearances come from the `.icon` file; corrected the versions (iOS/macOS 27, watchOS 26, Xcode 26 or later); dropped the openly licensed set option; added Integration Strategy.

## Task Dependencies

```mermaid
graph TD
    001[Task 001: Draw the carrot and build AppIcon.icon] --> 002[Task 002: Use AppIcon.icon in every app target and note it in the README]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Icon artwork
**Parallel Tasks:**
- ✔️ Task 001: Draw the carrot and build AppIcon.icon

### ✅ Phase 2: Project wiring
**Parallel Tasks:**
- ✔️ Task 002: Use AppIcon.icon in every app target and note it in the README (depends on: 001)

### Post-phase Actions

Build on a Mac VM (`scripts/mac-vm/run.sh build`), check the compiled icon in each app, and take the Home Screen, Dock and watch screenshots for the PR.

### Execution Summary
- Total Phases: 2
- Total Tasks: 2

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results

- `HealthTracker/Resources/AppIcon/AppIcon.icon`: an Icon Composer bundle with two hand-written SVG layers (carrot body, leaves) on a cream solid fill, square on iOS/macOS and circular on watchOS. A composed preview (`carrot.svg`) and an origin and licence note (`README.md`) sit next to it and are excluded from the app bundle.
- `project.yml`: `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` on the app and watch targets; the watch target lists the `.icon` in its sources. The asset catalog fallback wasn't needed.
- README "App icon" section; `.github/scripts/ui-test-selection.sh` maps `HealthTracker/Resources/` to SmokeTests (its `--check` would otherwise warn about the new unmapped folder).
- Mac VM (utm-mac-1, Xcode 27.2, XcodeGen 2.49.0): `run.sh build` passed with "macOS build: no warnings" and "iPhone build: no warnings"; actool compiled the icon in the HealthTracker (macOS, iOS simulator) and HealthTrackerWatch targets; no step copied the preview SVG or note. `xcrun assetutil --info` on the embedded watch app's `Assets.car` lists `AppIcon` (an iconstack with the carrot and leaves layers). Standalone actool runs for iphoneos, macosx and watchos produced no warnings.
- Screenshots: the iOS Home Screen in light and dark on an iPhone 17 simulator (iOS 27.2) shows the icon; the built Mac `AppIcon.icns`, exported to PNG, shows the rendered icon. `swift test` in HealthCore: 318 tests passed.

### Noteworthy Events

- Code review gate result: {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command can write a file in this workspace, and that approval wasn't given.\n\nThis is the command I tried to run:\n\n```bash\nprintf 'strikethroo-readiness:42cbe2ee-304e-46af-884d-bac9eaad0c87\\n' > strikethroo-readiness.txt\n```\n\n`printf` writes the exact text with a single trailing newline. Approve it when it comes up and I'll run it again, then check the file's bytes. You can also run it yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command can write a file in this workspace, and that approval wasn't given. This is the command I tried to run: ```bash printf 'strikethroo-readiness:42cbe2ee-304e-46af-884d-bac9eaad0c87\\n' > strikethroo-readiness.txt ``` `printf` writes the exact text with a single trailing newline. Approve it when it comes up and I'll run it again, then check the file's bytes. You can also run it yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
- Code Review: Failed; No reviewer performed a certified review (gate skipped, as expected in this environment).
- Independent review (a fresh general-purpose agent) of `git diff origin/main...HEAD`: no bugs or CLAUDE.md violations. Fixed: the plan's clarification row misdescribed `check-app-bundles.sh` (it matches `HealthCore_*.bundle`, `ReferenceFoods.json` and `Barcodes-*`). Ignored: the artwork reaches slightly past the task's "central 70 percent" guideline; the reviewer confirmed nothing is clipped by the watch circle or the iOS corner radius, and the screenshots show it intact.
- `simctl` can't switch the Home Screen to tinted icons, and in the dark screenshot the icon kept its light fill (the Home Screen's icon style is a separate setting from the system appearance). `screencapture` has no Screen Recording permission on the guest over SSH, so there is no Dock or Finder screenshot; the compiled `.icns` stands in. No watchOS simulator runtime is installed on the VMs.

### Necessary follow-ups

- Check the icon on a real device or Mac: the dark and tinted Home Screen styles, the Mac Dock and Finder, and the watch's app grid.
- Replace `AppIcon.icon` with a designed icon later (no setting change needed).
