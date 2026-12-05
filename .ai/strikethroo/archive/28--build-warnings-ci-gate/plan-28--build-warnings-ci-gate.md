---
id: 28
summary: "Fix the app's and packages' build warnings and make CI fail when a build or package compile reports any warning"
created: 2026-12-04
---

# Plan: Zero Build Warnings, Enforced in CI

## Original Work Order

> **#95 Resolve all build warnings and add a CI gate**
>
> I see a few when I build locally.

## Plan Clarifications

The user was not available; this plan was written in autonomous mode and the approval gate was skipped. No row below is a user answer. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| Which warnings exist today? | Auto-resolved from CI run 47459275492 (push to `main` at 5f6cf82, 2026-12-05), a clean `build-for-testing` on the `utm-mac-1` Mac VM for macOS and for `generic/platform=iOS Simulator` (Xcode 27.2), and a clean `swift build --build-tests` of HealthCore on Linux (Swift 6.4). Six compiler warnings, listed in Context. The iOS result bundle's `warningCount` is 3, the three app warnings. HealthCore, HealthSync, LabelScanning and HealthIntents have none. |
| Are these the warnings the user sees? | **User** (2026-12-04): chose the recommended default: to treat the six compiler warnings plus Xcode's "Update to recommended settings" project warning as the set. The generated project has `LastUpgradeCheck = 1600` (Xcode 16), which Xcode 27 flags in the Issue navigator but `xcodebuild` never prints. The PR asks the user to confirm a clean build in Xcode after merge. |
| What counts as a warning for the gate? | Assumption: every warning in the build's result bundle (`xcrun xcresulttool get build-results`, the same count Xcode's Issue navigator shows for a build), and every compiler warning in the `swift test` package steps. Runtime log lines are out: `CoreData: warning: Migration was completed by another client` (printed by a HealthStore test while it runs) and `appintentsmetadataprocessor … warning: Metadata extraction skipped` (a tool log line that Xcode doesn't count; `warningCount` excluded it). The `::warning::` annotations CI writes itself (retried tests, leftover runtimes) are not build warnings. |
| Should warnings also be errors in local builds? | **User** (2026-12-04): chose the recommended default: CI only. `project.yml` and `Package.swift` don't set warnings-as-errors, so an unused variable mid-edit doesn't stop a local build. The issue asks for a CI gate. |
| Which configuration does the gate check? | Assumption: Debug, which is all CI builds. No Release build is added (CI cost). |
| Is there an escape hatch for a warning that can't be fixed? | Assumption: no. YAGNI: nothing today needs one. If one appears (for example from an Apple SDK), the PR that meets it fixes the gate then. |
| How does the gate fit the CI cost? | Auto-resolved from `.github/workflows/ci.yml`: no new job or build. The iPhone and macOS jobs already produce result bundles; the gate reads them, which takes seconds. The package steps add a compiler flag to the `swift test` they already run. |
| Is backwards compatibility needed? | Auto-resolved: no. No data, schema, backup or UI change. |
| Does the macOS test result bundle hold the build's warnings? (refinement) | **Unresolved**, checked only for a `build-for-testing` bundle (count 3). Mitigation: Self Validation step 2 confirms it on a `test` bundle; if it lacks them, the macOS job splits into `build-for-testing` with its own bundle plus `test-without-building`, as the simulator job already does. |
| Does the Mac VM's `packages` preset change? (refinement) | Auto-resolved: yes, the same flag. `scripts/mac-vm/guest-run.sh` says its commands mirror `ci.yml`, so a local run catches a warning before CI does. |

## Executive Summary

The app has three compiler warnings, all the same: `FoodForm`, `MealForm` and `WeightForm` declare `@Environment(\.modelContext)` without importing SwiftData. HealthStore's tests have three more: two needless `try`s and one redundant `#require`. Xcode also shows a project warning because the generated project still says it was last upgraded by Xcode 16. This plan fixes all of them: an import in each form, small edits to two test files, and a `project.yml` option so XcodeGen writes the current Xcode version and the settings it recommends.

To keep it at zero, CI fails when any build reports a warning. The Apple jobs read the warning list from the result bundles they already make, print each warning as a GitHub annotation, and fail if there is one. The package steps (HealthCore on Linux; HealthStore, HealthSync, LabelScanning and HealthIntents on macOS) compile with warnings treated as errors. No new job runs, so the busy macOS runners do no more work.

Local builds don't change: warnings stay warnings in Xcode and in `swift build`, and only CI enforces zero.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| `HealthTracker/Foods/FoodForm.swift:25`, `HealthTracker/Log/MealForm.swift:22`, `HealthTracker/Weight/WeightForm.swift:8`: "cannot use class 'ModelContext' in a property declaration member of a type not marked '@_implementationOnly'; 'SwiftData' was not imported by this file" (iOS and macOS). | Each file imports SwiftData. | The type comes from SwiftData; the file must import it. |
| `Packages/HealthStore/Tests/HealthStoreTests/RecipeStoreTests.swift:472` and `:488`: "no calls to throwing functions occur within 'try' expression". | No needless `try`. | Compiler warning. |
| `Packages/HealthStore/Tests/HealthStoreTests/MigrationTests.swift:358`: "'#require(_:_:)' is redundant because … never equals 'nil'". | Uses the URL directly. | Compiler warning. |
| Generated project has `LastUpgradeCheck = 1600`; Xcode 27 shows "Update to recommended settings". | `project.yml` sets XcodeGen's `options.xcodeVersion` for Xcode 27.2, plus any setting Xcode then still recommends. | Project warning the user sees in Xcode. |
| CI passes with warnings. | CI fails on any build warning, with each one as an annotation. | Issue #95. |

### Background

- CI (`.github/workflows/ci.yml`): `linux` runs `swift test` for HealthCore in `swift:6.4`; `macos` runs `swift test` for the four Apple packages, then `xcodebuild test` on macOS with `-resultBundlePath build/results/macos.xcresult`; `simulator` (iPhone, plus iPad on PRs) runs `build-for-testing` without a result bundle, then `test-without-building` with one.
- Each app warning appears twice in the CI log for each platform; they are the same three, and the result bundle counts them once.
- Compiler warnings come back only on a clean build. CI always builds clean, so the gate sees every warning.
- `scripts/mac-vm/run.sh` reached `utm-mac-1` on 2026-12-04, which is where the local findings above came from.

## Architectural Approach

```mermaid
flowchart TD
  Fix[Fix 6 compiler warnings + project upgrade] --> Gate
  subgraph Gate[CI gate, no new jobs]
    L[linux: swift test with warnings as errors]
    P[macos: package swift test with warnings as errors]
    M[macos: xcodebuild test -> macos.xcresult -> check script]
    S[simulator: build-for-testing -> build result bundle -> check script]
  end
  Gate --> Req[Required check: HealthTracker iOS Simulator + macOS]
```

### Fix the existing warnings
**Objective**: Reach zero warnings on every platform and package.

Add `import SwiftData` to the three forms. Remove the two needless `try`s in `RecipeStoreTests`. In `MigrationTests`, read the sync-state configuration's URL without `#require`. In `project.yml`, set `options.xcodeVersion` so XcodeGen writes Xcode 27.2's `LastUpgradeCheck` and default settings. Then open the generated project in Xcode on the Mac VM: if Xcode still offers recommended settings, add each one to `project.yml` (in `settings.base` of the targets, or project-wide), never by editing the generated project. Settings that would change behaviour (for example turning on user script sandboxing, which a script phase could break) are listed in the PR.

### Gate the Xcode builds
**Objective**: Fail CI when an app, test or embedded package target reports a warning.

A new script, `.github/scripts/check-build-warnings.sh <xcresult> <label>`, runs `xcrun xcresulttool get build-results --path <xcresult>` and reads it with `jq` (already used in the workflow). It prints each warning as `::warning file=…,line=…::message` so it shows on the PR's Files tab, prints the count, and exits non-zero when it is not zero. The macOS job runs it on `build/results/macos.xcresult` after the test step, also when the tests failed (skipped only when no bundle was written), so one run reports both. The simulator job's `build-for-testing` step gets its own result bundle outside `build/results` (so it isn't uploaded with the test results), and the script runs on it. Both iPhone and iPad runs check, because both build. A warning fails the job, so the required check `HealthTracker (iOS Simulator + macOS)` fails with no change to its logic.

### Gate the package builds
**Objective**: Fail CI when a package or its tests compile with a warning.

The `swift test` commands for HealthCore (Linux) and for HealthStore, HealthSync, LabelScanning and HealthIntents (macOS) pass `-Xswiftc -warnings-as-errors`. The packages are local, so the flag applies only to this repository's code. The ReferenceFoodsGenerator and ReferenceFoodSources targets in HealthCore are built by `swift test`, so they are covered too. `scripts/mac-vm/guest-run.sh`'s `packages` preset gets the same flag.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **`xcresulttool` output format changes**: the JSON shape of `get build-results` could change with Xcode.
    - **Mitigation**: The script fails loudly when the expected `warningCount` field is missing, instead of passing. Prove the gate once by pushing a deliberate warning and seeing the job fail, then remove it.
- **`-warnings-as-errors` changes the build hash**: the packages rebuild from scratch on the Mac VM the first time.
    - **Mitigation**: One-off cost; CI always builds clean anyway.
- **New warnings from a runner image or Xcode update** fail unrelated PRs.
    - **Mitigation**: Xcode is pinned to 27.2 in `setup-xcode`. A warning from a newer Xcode is fixed when the pin moves.
</details>

<details>
<summary>Implementation Risks</summary>

- **Xcode's recommended settings can only be seen in the Xcode GUI**.
    - **Mitigation**: Check on the Mac VM's GUI session (screenshot of the Issue navigator). If that is not possible, apply `options.xcodeVersion`, say in the PR that the recommended-settings warning is unverified, and ask the user to confirm (per the Mac-blocker memory, open an issue rather than block).
</details>

<details>
<summary>Integration Risks</summary>

- **Open PRs and plans in flight may add warnings**: #67 (plan 12, reminders), #77 and every plan in this batch (15–27) build on `main`. After this merges, any of them with a warning fails CI.
    - **Mitigation**: Merge this early. The failure names the file and line, so the fix is quick. Plan 27 (watchOS app) adds a target that the gate covers automatically.
- **#77 (parallel iPhone UI tests) edits the same `simulator` job**.
    - **Mitigation**: Whichever merges second rebases; the gate is one extra step plus a result bundle path.
</details>

## Success Criteria

### Primary Success Criteria
1. A clean `build-for-testing` of the `HealthTracker` scheme for macOS and for the iOS Simulator has `warningCount` 0 in its result bundle.
2. `swift build --build-tests -Xswiftc -warnings-as-errors` succeeds for all five packages (HealthCore on Linux and macOS, the others on macOS).
3. The generated project's `LastUpgradeCheck` matches Xcode 27.2, and Xcode's Issue navigator shows no project warning.
4. A CI run with one deliberate warning in app code fails the `macos` and `simulator` jobs with an annotation on that line; one in a package fails its package step. The final PR has neither.
5. No new CI job, and the Apple jobs' durations stay within normal run-to-run variation.

## Self Validation

1. On Linux: `cd Packages/HealthCore && swift build --build-tests -Xswiftc -warnings-as-errors --scratch-path /tmp/hc-clean` succeeds.
2. On the Mac VM (also confirm, with one deliberate warning, that a `xcodebuild test` result bundle reports it): `scripts/mac-vm/run.sh sh bash -c '…'` running `xcodegen generate`, a clean `xcodebuild build-for-testing` with `-resultBundlePath` for `platform=macOS` and for `generic/platform=iOS Simulator`, then `.github/scripts/check-build-warnings.sh` on each bundle; both report 0. Also `grep LastUpgradeCheck HealthTracker.xcodeproj/project.pbxproj`.
3. On the Mac VM: `scripts/mac-vm/run.sh packages` passes with the new flag.
4. On the Mac VM GUI: open the project in Xcode, build, and capture the Issue navigator with `screencapture`; confirm no warnings and no "Update to recommended settings".
5. Push a throwaway commit with an unused variable in `HealthTracker/` and one in `Packages/HealthCore`; confirm the `simulator`, `macos` and `linux` jobs fail with annotations on those lines (`gh run view --log-failed`). Revert it in the same PR, so the PR's final run is green.
6. `actionlint` on the changed workflow passes.

## Documentation

- README's CI section: the gate (warnings fail the `macos`, `simulator` and `linux` jobs, how annotations show) and how to see warnings locally.
- CLAUDE.md: one line that CI fails on any build warning, so new code must build warning-free.
- `docs/mac-vm.md`: note that the `packages` preset treats warnings as errors.
- No AGENTS.md exists.

## Resource Requirements

### Development Skills
Swift 6 compiler diagnostics, XcodeGen options, GitHub Actions, `xcresulttool` and `jq`.

### Technical Infrastructure
The existing runners, Xcode 27.2, XcodeGen, the Mac VM for local checks. No new dependencies.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:** nothing.
- **Lands before:** every other plan from 15 to 31 (recommended), because once this CI gate is in, every later PR must build without warnings. Landing it first means each later plan fixes only its own warnings.

- Out of scope: runtime log warnings from tests, CI's own `::warning::` annotations, Release builds, SwiftLint or other linters.
- Overlap with other plans in this batch: every plan that touches code (15–27) must build warning-free once this merges; plan 27 (watchOS app) adds a target and its PR's iPhone build is gated. Merging this first gives the others a clear rule.
- Change Log: 2026-12-04, created and refined in autonomous mode by a subagent; the approval gate was skipped because the user was unavailable. Refinement added the Mac VM preset parity, the "result bundle outside `build/results`" detail, the deliberate-warning proof, and the #77 overlap. Open questions are marked in Plan Clarifications.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: Fix existing build warnings] --> 002[Task 002: Gate CI on build warnings and document it]
```

### ✅ Phase 1: Fix the warnings
**Parallel Tasks:**
- ✔️ Task 001: Fix the existing build warnings

### ✅ Phase 2: Gate CI
**Parallel Tasks:**
- ✔️ Task 002: Gate CI on build warnings and document it (depends on: 001)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 2

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- Fixed the six compiler warnings: `import SwiftData` in `FoodForm`, `MealForm` and `WeightForm`; two needless `try`s in `RecipeStoreTests`; a redundant `#require` in `MigrationTests`. Also set `options.xcodeVersion: "27.2"` in `project.yml`, which writes `LastUpgradeCheck = 2720`.
- Gated CI on build warnings with no new job:
  - `swift test -Xswiftc -warnings-as-errors` in every package step. The Mac VM's `packages` preset uses the same flag.
  - `.github/scripts/check-build-warnings.sh` reads `xcresulttool get build-results` from the macOS test bundle and from the simulator jobs' new `build/build.xcresult` bundle. It annotates each warning with its file and line, and fails on any.
- Documented the gate in the README ("Build warnings"), CLAUDE.md and `docs/mac-vm.md`.
- On the Mac VM, clean `build-for-testing` bundles for macOS and the iOS Simulator have `warningCount` 0, and the four Apple packages compile with warnings as errors. A deliberate warning appeared in an `xcodebuild test` bundle, and the script failed on it with a file and line annotation.

### Noteworthy Events
- Tasks were executed inline by the orchestrator rather than by sub-agents. The plan was small and had to merge first.
- The Strikethroo review gate skipped, as expected in this environment. JSON line, verbatim:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}`
  The full line repeats the same readiness failure: the `claude` harness didn't write its readiness file, and codex, cursor-agent, gemini, copilot and opencode aren't on PATH.
- An independent review by a fresh general-purpose subagent found no significant bugs.
  - Acted on: use `!cancelled()` instead of `always()` on the check steps.
  - Ignored:
    - Percent-decoding of paths with spaces. No such path exists on the runners.
    - Duplicate annotations from the iPhone and iPad builds. This is expected.
    - Absolute paths for generated sources. They still fail the step.
- HealthStore's `BackupTests.recipesRoundTripWithIngredientsLinkedToTheRestoredFoods` failed twice on the busy Mac VM and then passed alone and in a full run. This plan doesn't touch it, and it passed in #67's CI.
- The macOS job's result-bundle check was proved on the Mac VM, not on CI. In the CI probe run, the HealthCore probe failed the macOS package step first, as intended, so `xcodebuild test` didn't run.
- The user answered the open questions mid-execution with the recommended defaults. Merging origin/main brought in the updated plan and CI changes #97, #117 and #120, with no conflict in the gate.

### Necessary follow-ups
- The user should confirm in Xcode 27.2's Issue navigator that a clean build shows no warnings and no "Update to recommended settings".
