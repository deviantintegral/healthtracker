---
id: 56
summary: "Make label scans finish sooner after Read Label by prewarming the on-device model and reading each photo as it is taken, with per-stage timing to measure it, without changing the prompt or readings"
created: 2026-12-07
---

# Plan: Faster Label Scans

## Original Work Order

From issue #118, "Reading labels feels slow on an iPhone 16 Pro":

> Or as my wife says "unacceptably slow".
>
> It's about 10-15 seconds for me. Could we:
>
> - Use private cloud compute with the right icloud entitlements?
> - Somehow make this asynchronous? but then confirming / dealing with discrepancies is hard.

(No comments.)

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which approaches does the plan cover? | User (2026-12-07): a faster pipeline (prewarm the model, start OCR as photos are taken, avoid repeated prompt-budget work) and per-stage timing. Not covered: Private Cloud Compute (needs the paid developer account the project doesn't have; the `HEALTHTRACKER_PCC` flag stays as is), Read Later on Scan Label (the barcode flow's background reading), and streaming the reading into the form. |
| How is success judged? | User (2026-12-07): before and after, with no fixed target. The user runs the evaluation on an Apple Intelligence Mac on `main` and on the branch and tries a scan on the iPhone. A measured improvement with the same readings counts. CI and the Mac VMs can't run the real model. |
| May the plan change what the model is sent? | User (2026-12-07): no. The prompt (instructions, text, photos and their sizes, the prompt shape `PromptBudget` picks) stays the same, so readings and accuracy are unchanged. Only when the work happens, and how often it repeats, change. |
| Which entry points get the early work? | User (2026-12-07, approved scope): the Scan Label sheet (`CaptureSheet`) on iOS and macOS. On the Mac, File > New Food from Photos…, drop and paste open the same sheet with photos already in it, so they get it too. Background barcode scans (`PendingScanRunner`) and recipe import get only the shared pipeline changes. |
| Is backwards compatibility needed? | User (2026-12-07, approved scope): no. No schema, backup or stored-format change. |
| How does the evaluation measure the early-start path? | User (2026-12-07, refinement): every run goes through the prepared path, with no second pass, so the run stays as long as today (3 scans per fixture, 90-minute limit). Each run reports time before Read Label, time after it (the user's wait) and per-stage seconds. The comparison is the branch's time after Read Label against `main`'s total scan time on the same fixtures. |
| Where do OCR results live when a photo moves between slots? | Auto-resolved (refinement): OCR is keyed to the photo, not the slot. Swap on the Mac moves each result with its photo, and replacing or removing a photo drops its result. `PromptBudget` reads front and panel differently, so the prompt-budget step uses the photos' slots at the moment it runs, and is redone if a slot changes after it ran. |
| Which signpost subsystem? | Auto-resolved (refinement): the package doesn't know the app's bundle ID, so `LabelScanner` takes an optional `OSSignposter` (none by default), and the app passes one with subsystem `ca.furrypaws.healthtracker`, category `LabelScanning`, as `PendingScanRunner`'s `Logger` does. |

## Executive Summary

Scanning a label takes 10–15 seconds on an iPhone 16 Pro, counted from Read Label. All of the work starts at that tap. Vision OCR reads both photos, then `PromptBudget` counts tokens for up to seven prompt shapes (scaling the photos for each), then a new, cold `LanguageModelSession` loads the model and reads the label. The user spends seconds choosing and taking the panel photo, and the model sits idle the whole time.

This plan moves the work that doesn't depend on Read Label into the time the user is already spending in the sheet. The on-device model is prewarmed when Scan Label opens, and each photo's OCR starts as soon as it's in its slot. The prompt budget is worked out as soon as both photos (or the only one) are in. Read Label then starts the model with that done. The prompt-budget step also stops scaling the same photo more than once. Signposts and the evaluation report time each stage (OCR, prompt budget, model), so the before and after can be compared and the remaining time attributed.

The prompt is unchanged, so readings stay the same as today: greedy sampling (plan 37) makes them repeatable, and the evaluation can confirm it. The model call itself (image encoding and generation) is likely most of the time and isn't made shorter here. How much this saves is unknown until the user measures it, and the per-stage timing shows what's left for a later plan.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Nothing runs until Read Label; then OCR, prompt budget and the model run in sequence | OCR runs per photo as it's added, the prompt budget once the photos are in, and only the model is left at Read Label (or whatever early work isn't finished yet) | The user's time choosing and taking photos is idle today |
| A new `LanguageModelSession` is created for the model call, cold | The sheet prewarms the on-device model when it opens, and the scan uses the prewarmed session | Loading the model is part of the wait |
| `PromptBudget.choose` scales each photo for every candidate it counts, and the reader scales the chosen one again | Each scaled size is made once per scan and reused | Repeated image scaling for the same output |
| The evaluation reports total seconds per scan only (`RepeatScans`) | Per-stage seconds (OCR, prompt budget, model) per scan, plus totals and averages; signposts for the same stages in Instruments | We can't tell where the 10–15 s go |
| Cancel dismisses the review sheet without explicitly stopping the scan | Cancelling, or closing the sheet, cancels early work and the scan; replacing a photo discards its old OCR | Early work must not run on, or leak a stale result into a reading |

### Background

- Pipeline: `LabelScanner.scan` (`Packages/LabelScanning/Sources/LabelScanning/LabelScanner.swift`) checks model availability, runs `DocumentReader` OCR on both photos concurrently, then tries each model tier through `FoundationModelLabelReader`, then HealthCore's `LabelDraftBuilder`. The same scanner serves Scan Label, background barcode scans (`PendingScanRunner`) and barcode label checks.
- `FoundationModelLabelReader.read` chooses a `PromptPlan` (on-device only; PCC has no token counter and takes the first candidate), then makes one guided request with the photos. If that throws, it transcribes the photos and then structures the text (two calls). It creates a new `LanguageModelSession` for each request, with greedy `GenerationOptions` (plan 37) and instructions in the app's language (`instructions(for:)`, plans 37 and 55).
- `PromptBudget` (`ModelSelection.swift`) lists up to seven candidates: both photos at full size, 1024 and 768, then the panel alone at the same sizes, then text only. When OCR found at least four table rows, full size is skipped. `choose` returns the first candidate within the context size minus `reservedTokens`. Its output depends only on the photos and the OCR text, so it can run before Read Label and pick the same plan.
- App flow: `CaptureSheet` (`HealthTracker/Scanning/CaptureSheet.swift`) takes the front, then the panel, then Read Label switches to `ScanReviewSheet`, whose `.task` calls `LabelScanService.review(of:)`. It shows "Reading the label…" and a Cancel button. UI tests replace OCR and the model with a stub (`LabelScanService.stubArgument`).
- Measurement: the evaluation (`LABEL_SCANNING_EVALUATION=1`, an Apple Intelligence Mac only) scans each fixture three times through `RepeatScans`, which times the whole `scanner.scan`. Vision OCR and Apple Intelligence don't run in the Mac VMs or on CI.
- `LanguageModelSession.prewarm(promptPrefix:)` loads the model's resources ahead of a request on that session. How much it saves for an image prompt is undocumented; the timing shows it.

## Architectural Approach

The scanner gains a way to start a scan before the user commits to it. A prepared scan, held by the sheet, owns a prewarmed session, OCR started per photo, and the prompt plan worked out once the photos are known. Read Label hands it to the scanner, which awaits whatever isn't finished and then calls the model. `LabelScanner.scan(front:panel:)` stays for the paths with nothing to prepare (background scans, label checks, tests) and runs the same stages in order. All of it lives in `Packages/LabelScanning`. The decisions involved (which plan to use, when early results are stale) need no new HealthCore rules, because the prompt-budget rules already live in `PromptBudget`.

```mermaid
flowchart LR
    subgraph Sheet["CaptureSheet (time the user already spends)"]
        Open[Sheet opens] --> Warm[Prewarm on-device session]
        Front[Front photo in slot] --> OCRF[OCR front]
        Panel[Panel photo in slot] --> OCRP[OCR panel]
        OCRF --> Budget[Prompt budget, each size scaled once]
        OCRP --> Budget
    end
    Read[Read Label] --> Await[Await unfinished early work]
    Warm --> Await
    Budget --> Await
    Await --> Model[Model reads label, same prompt as today]
    Model --> Draft[LabelDraftBuilder] --> Review[Review form]
```

### Preparing a Scan Early

**Objective**: start everything that depends only on the photos while the user is still in the sheet, and use it at Read Label.

- `LabelScanning` gets a prepared-scan type, created from a `LabelScanner`. It records the photo in each slot, starts that photo's OCR as a task, and cancels and replaces the task when the photo is replaced or removed. Once every photo the user will send is known, it starts the prompt-budget step. The sheet runs that step when both slots are full, or at Read Label when one was skipped. Read Label never waits for a step that's already done, and never uses OCR of a photo that's no longer in its slot.
- Prewarming: the prepared scan creates the on-device session with the same instructions the reader uses (`instructions(for:)` in the app's language) and calls `prewarm`. The reader accepts a session for its first, guided request, so the prewarmed one is used. The fallback's extra sessions (transcribe, then structure) stay as today. A model tier without a prewarmed session (PCC, when built in) creates its sessions as today. Prewarming only happens when the on-device model is available. When it isn't, the sheet skips it, and Read Label shows the unavailable reason as today.
- `scan(prepared:)` returns the same `ScanOutcome` as `scan(front:panel:)` for the same photos, and both share one implementation of the model and draft stages, so they can't drift. Tests use stub OCR and readers to check: the same input and outcome either way; a replaced photo's old OCR is never used; cancellation stops OCR and the model; Read Label before OCR finishes awaits it rather than scanning without it.
- `LabelScanService` gains the app-side entry point for the prepared scan, and the UI-test stub covers it, so CI's Scan Label UI tests go through the new path.

### Using It in the Scan Label Sheet

**Objective**: wire the prepared scan into `CaptureSheet` and `ScanReviewSheet` with no visible change apart from finishing sooner.

- `CaptureSheet` creates the prepared scan when it appears (prewarming then), updates it when a slot's photo changes (camera, photo library, file panel, drop, paste, Swap, Remove, Replace), and hands it to `ScanReviewSheet` at Read Label, which runs `scan(prepared:)` instead of `review(of:)`.
- Dismissing either sheet (Cancel, swipe, Escape, closing the window) cancels the prepared scan's tasks. On the Mac, each window's sheet has its own prepared scan, so multiple windows don't share work.
- OCR is keyed to the photo, so Swap on the Mac moves each result with its photo. A prompt-budget result made before the swap is redone, because `PromptBudget` treats front and panel differently (see Plan Clarifications).
- No new UI, text, menu command or shortcut. The review form, flags and Possible Duplicate behave as today.

### Prompt-Budget Work Done Once

**Objective**: stop re-scaling the same photo while counting tokens.

- During `promptPlan`, each photo's scaled image is made once per `maxImageSide` and kept for the scan. The chosen plan's images are reused for the request instead of being scaled again. The candidates, their order, the counting and the choice are unchanged, so the same `PromptPlan` is picked. A unit test checks that the reader's chosen plan and the images it sends match today's for stubbed token counts.
- Background barcode scans and label checks get this change through the shared reader. Recipe import has its own reader and is not changed.

### Per-Stage Timing

**Objective**: see where a scan's time goes, before and after.

- LabelScanning records each stage's duration: OCR (front and panel), prompt budget, the model request (with its `ReadingStrategy`, so a fallback's two calls show), and draft building. It emits an `OSSignposter` interval per stage when the app passes a signposter (subsystem `ca.furrypaws.healthtracker`, category `LabelScanning`; see Plan Clarifications), so an Instruments trace on the iPhone shows them. It also returns the durations alongside the outcome, for the evaluation. They aren't shown in the UI or stored.
- For a prepared scan, the report separates time spent before Read Label from the time after it. The time after Read Label is what the user waits for.
- The evaluation runs every scan through the prepared path (see Plan Clarifications): it prepares the scan, waits for the early work to finish, as the user taking photos would, then scans as Read Label does. Each run's line gains per-stage seconds, time before Read Label and time after it. A summary table gives the average per stage, before, after and in total. There is no second pass, so the run is as long as today. The plain entry point's equal outcome is covered by the stubbed package tests.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The saving may be small**: the model call (image encoding plus generation) may be most of the 10–15 s, and none of this shortens it.
    - **Mitigation**: the per-stage timing says how much each stage costs, so the PR reports the real gain. Bigger cuts (smaller prompts, streaming, Read Later, PCC) were out of scope by the user's choice. The timing gives a later plan the evidence.
- **Prewarm may not help image prompts, or may cost memory or battery when the user abandons the sheet**.
    - **Mitigation**: prewarm only when the on-device model is available and the sheet is open, and cancel on dismissal. The model stage's time on the branch, compared with `main`'s, shows its effect. If prewarming shows no gain, the PR says so and the plan keeps the cheaper OCR changes.
- **A stale early result reaches the model** (OCR from a replaced or swapped photo, or a plan from an older set of photos).
    - **Mitigation**: the prepared scan keys each result to the photo it was made from and drops it when the slot changes. Unit tests cover replace, remove and swap before and after OCR finishes.
- **Concurrency warnings**: CI fails on any warning, and the prepared scan crosses the main actor and background tasks.
    - **Mitigation**: keep it `Sendable` with `CGImage` wrapped as today (`LabelPhoto`). Build the package and app on a Mac VM before pushing.
- **The guided request's prewarmed session must have the same instructions as today**, or readings change.
    - **Mitigation**: one source for instructions (`instructions(for:)`) feeds both. A test checks the session's instructions match the language the scanner uses.
</details>

<details>
<summary>Implementation Risks</summary>

- **Real-model results can't be checked in CI or the VMs**.
    - **Mitigation**: CI covers the logic with stubs. The user runs the evaluation on an Apple Intelligence Mac and a scan on the iPhone. The PR lists both as unverified until then.
- **Cancelling early work on dismissal on the Mac across windows**.
    - **Mitigation**: the prepared scan belongs to its sheet's state, and a UI test closes the sheet after adding photos. The stub records that its work was cancelled.
</details>

## Success Criteria

### Primary Success Criteria

1. In Scan Label on iOS and macOS, OCR of each photo starts when it's added, the on-device model is prewarmed when the sheet opens, and Read Label runs only what isn't finished. Package tests show `scan(prepared:)` and `scan(front:panel:)` give the same outcome for the same photos.
2. `PromptBudget` picks the same plan as before for the same photos and OCR, and each scaled size is made once per scan (unit tests).
3. The evaluation report shows per-stage seconds, time before Read Label and time after it, per run and as averages, for scans through the prepared path. Signposts show the same stages in Instruments.
4. Cancelling or closing the sheet, and replacing, removing or swapping a photo, never lets stale or cancelled work reach the model (unit and UI tests).
5. No change to the prompt, the readings, stored data, backups or visible UI. LabelScanning, HealthCore and app tests pass on CI with no warnings.
6. After merging, the user's evaluation run on the branch shows the same readings as `main`, and its average time after Read Label is lower than `main`'s average total scan time on the same fixtures. (The user's check; unverified in the PR.)

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux (no HealthCore change expected; it must still pass).
2. Run `scripts/mac-vm/run.sh packages` to build and test LabelScanning on a Mac VM (exit 75 means no VM: push and rely on CI). Check the new prepared-scan, staleness, cancellation and prompt-budget tests pass and the build has no warnings.
3. Run the affected UI tests only, on a Mac VM with `-only-testing:`: the Scan Label tests on macOS and iOS (stubbed scanner), plus a new one that adds photos and cancels. Leave the full suites to CI.
4. On a VM, run the LabelScanning tests without `LABEL_SCANNING_EVALUATION` and check the evaluation suite is skipped, not failed. Check a stubbed test (stub OCR and reader with fixed delays) reports per-stage durations and the time before and after Read Label in the expected order and roughly the expected sizes, and that the report's summary table is built from them.
5. In the PR, write the commands for the user's before-and-after run (the evaluation on `main` and on the branch on an Apple Intelligence Mac, then compare the per-stage tables), and an Instruments signpost check on the iPhone. List real-model timing, prewarm's effect and identical real readings as **unverified** until the user runs them.

## Documentation

- README "Label scanning", How it works: say that OCR starts as each photo is added and the model is prepared when Scan Label opens, so Read Label does less, and that the evaluation reports time per stage. No change to Privacy (nothing new leaves the device or is stored).
- CLAUDE.md: no change needed. The rules for where scanning code lives and that tiers pass through `ScanModel` are unchanged.
- `docs/backup-format.md`: no change.

## Resource Requirements

### Development Skills

Swift concurrency (tasks, cancellation, `Sendable`), Foundation Models (`LanguageModelSession`, `prewarm`), Vision, `OSSignposter`, SwiftUI sheet state on iOS and macOS, Swift Testing.

### Technical Infrastructure

The Mac VMs (`scripts/mac-vm/run.sh`) and CI for builds and stubbed tests. An Apple Intelligence Mac and the user's iPhone for real timings. No new dependencies.

## Integration Strategy

The prepared scan sits beside `LabelScanner.scan(front:panel:)` and shares its model and draft stages. Background scans, label checks and the Possible Duplicate review keep calling the existing entry points. PCC, when built in, is still tried first at Read Label, with its own sessions. Only the on-device session is prewarmed.

## Notes

- Out of scope (user, 2026-12-07): Private Cloud Compute, Read Later on Scan Label, streaming into the form, smaller or fewer photos, recipe import. The per-stage timing is meant to inform whether to take any of them up later.
- UI evidence (POST_PLAN hook): no screen, menu or flow changes visibly, so the PR's Screenshots section says "None". The Scan Label UI tests still run, through the new path.
- Change log:
  - 2026-12-07: Created from issue #118 with the user's answers (scope, success measure, unchanged prompt, entry points).
  - 2026-12-07: Refined (interactive). The evaluation measures only the prepared path, with no second pass (user). OCR results are keyed to the photo, so Swap moves them (auto-resolved). The app passes the signposter (auto-resolved). Success criterion 6 compares the branch's time after Read Label with `main`'s total scan time.
- Issue link for the PR: `Refs: #118`, not `Closes`, until the user confirms the speed is acceptable.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: Early scan work rules] --> 002[Task 2: Prepared label scan]
    002 --> 003[Task 3: Evaluation timing]
    002 --> 004[Task 4: Scan Label sheet]
    002 --> 005[Task 5: README]
```

### ✅ Phase 1: Early Work Rules
**Parallel Tasks:**
- ✔️ Task 1: Early scan work rules in HealthCore

### ✅ Phase 2: Prepared Scan
**Parallel Tasks:**
- ✔️ Task 2: Prepared label scan, prompt budget once, prewarm and per-stage timing (depends on: 1)

### ✅ Phase 3: Evaluation, App and Docs
**Parallel Tasks:**
- ✔️ Task 3: Evaluation reports per-stage timing (depends on: 2)
- ✔️ Task 4: Wire the prepared scan into Scan Label (depends on: 2)
- ✔️ Task 5: README (depends on: 2)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-07

### Results
- HealthCore `EarlyScanWork` decides which early work is stale (OCR follows the photo, the prompt budget the slots); Linux tests.
- LabelScanning: `LabelScanner.prepare()`, `PreparedLabelScan` and `scan(prepared:)`; `scan(front:panel:)` runs the same stages. `LabelReader.preparation(language:prewarm:)` splits the Foundation Models reader into a prompt-budget stage (`PromptBudget.plan`, each size scaled once) and a read stage that uses the prewarmed session. The prompt is unchanged. `ScanTiming`/`ScanReport` and `OSSignposter` intervals per stage.
- The evaluation runs every scan through the prepared path and reports per-stage, before and after Read Label times, with an average table.
- App: `CaptureSheet` prepares the scan on appear, updates it on every slot change, and cancels it on Cancel; releasing it on dismissal cancels its work. `ScanReviewSheet` reads through it. Signposter subsystem `ca.furrypaws.healthtracker`, category `LabelScanning`.
- Tests: HealthCore on Linux; LabelScanning on a Mac VM (41 tests, no warnings); app build on a Mac VM (macOS and iPhone, no warnings); ScanFlowTests on macOS and iOS (VM), including a new cancel-then-scan-again test.

### Noteworthy Events
- Tasks were executed by the plan agent directly, not by dispatched sub-agents: they shared one new API and its concurrency design, so splitting them would have cost more context than it saved.
- Deviation from the plan's Background note ("no new HealthCore rules"): the staleness bookkeeping went into HealthCore (`EarlyScanWork`) so it's tested on Linux, as CLAUDE.md asks of label scanning rules.
- Review gate JSON line (verbatim):

```
{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create the file. Claude Code blocked the shell command before it ran, because writing to a file in the workspace needs your approval and that approval wasn't given. I haven't tried another way around that check, and I haven't used a file editing tool.\n\nThis is the command I tried to run:\n\n```bash\nprintf 'strikethroo-readiness:57f98888-05c1-4c32-b606-14f06da6ebd5\\n' > strikethroo-readiness.txt\n```\n\nIf you approve it when the prompt appears, I'll run it again and check that the file holds exactly those bytes. You can also run it yourself in the workspace. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create the file. Claude Code blocked the shell command before it ran, because writing to a file in the workspace needs your approval and that approval wasn't given. I haven't tried another way around that check, and I haven't used a file editing tool. This is the command I tried to run: ```bash printf 'strikethroo-readiness:57f98888-05c1-4c32-b606-14f06da6ebd5\\n' > strikethroo-readiness.txt ``` If you approve it when the prompt appears, I'll run it again and check that the file holds exactly those bytes. You can also run it yourself in the workspace. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
```

- Independent review (fresh general-purpose subagent over `git diff origin/main...HEAD`). Fixed: (1) bug: a model that became available after Scan Label opened made Read Label fail, because no OCR had been started; OCR now runs regardless of availability and Read Label uses a scanner made then, as before; (2) a cancelled scan now tries no further model tier; (3) a stale doc reference (`update(_:of:)`); (4) a timing upper bound likely to flake on CI was widened (OCR 1 s, bound 800 ms). Ignored: keeping the preparing scanner inside `PreparedLabelScan` (the app deliberately makes a new scanner at Read Label so availability is fresh, which is the fix for (1)); extra tests for a budget dropped mid-count, `update()` during a scan and a second `scan(prepared:)` (behaviour reviewed as correct and guarded by the cancelled flags); a direct test of `read(_:planned:session:)` (needs the real model; prompt equivalence rests on review, noted in the PR).
- Cleanup: the review sheet's unprepared fallback (`LabelScanService.review(of:)`) was removed; Scan Label always reads through a prepared scan.

### Necessary follow-ups
- The user runs the evaluation on `main` and on the branch on an Apple Intelligence Mac, and tries a scan on the iPhone (with an Instruments signpost trace if wanted), to judge success criterion 6 and whether to close #118.
