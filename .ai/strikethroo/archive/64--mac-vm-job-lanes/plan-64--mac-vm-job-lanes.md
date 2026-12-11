---
id: 64
summary: "Split each Mac VM's single job lock into lanes (one macOS UI run, one simulator run, one compile job) so jobs overlap, make run.sh wait on both VMs, and let packages run one package's tests"
created: 2026-12-10
---

# Plan: Mac VM Job Lanes

## Original Work Order

> Let the two Mac VMs serve more agents at once. Split the single per-guest lock in scripts/mac-vm/guest-run.sh into lanes so compile-only jobs (build, packages) run concurrently and never wait behind a UI test run; macOS UI tests stay exclusive (one GUI session); iPhone jobs get their own simulator. Fix run.sh waiting only on the first busy host (it picks up[0] and never re-checks the other guest). Make `--changed` fast enough that agents use it instead of hand-picking classes.
>
> Hard constraints: no additional VMs, no self-hosted CI runners, each guest has 6 cores and 16 GB.
>
> Boundaries with the sibling plans: plan 63 owns .github/workflows/ci.yml and .github/scripts/ui-test-selection.sh (it replaces the "every gate test" fallback with a small core tier, which is what will make `--changed` shorter; plan 64 only has to use that selection and say so as a dependency). Plan 65 owns the UI tests' time budget and launch consolidation. Plan 66 is an @Observable pilot in app code.

## Plan Clarifications

The user answered on 2026-12-10. Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| Branches started before this change carry the old scripts, which only know the single per-VM lock. How are their VM jobs treated until the branch takes `main`? | User (2026-12-10): block old scripts. An old-script job gets exit status 75 (no VM, fall back to CI) until its branch takes `main`. |
| How many iPhone or iPad simulator test runs may one VM do at once? | User (2026-12-10): one per VM. Proposed from the disk finding (both guests sit at the 25 GiB cleanup floor) and approved at the scope check. The "trial two" option was not chosen. |
| `run.sh sh CMD` runs any command. What may it overlap with? | User (2026-12-10): nothing. It keeps the whole VM, as now. `packages` gains package and filter arguments so targeted package tests use the compile lane. A caller-declared lane was not chosen. |
| What is the scope? | User (2026-12-10) approved: "up to three jobs per VM at once: one macOS UI run, one simulator run, one compile job at lower priority; run.sh polls both VMs while waiting; only scripts/mac-vm, docs/mac-vm.md and the VM lines in CLAUDE.md/README change". |
| Is backwards compatibility required? | Resolved in planning, and no other compatibility work was requested: preset names, exit status 75, `HEALTHTRACKER_MAC_WAIT` and `HEALTHTRACKER_MAC_HOSTS` keep their meaning. The lock itself is not compatible (first row). |
| What does this plan do for `--changed`? | Resolved with the coordinator: `--changed` gets shorter through plan 63 (a core tier in the selection script) and plan 65 (the tests' own time). This plan adds no selection logic. It only removes queueing around `--changed` runs. |
| Which lane does each preset use? | Auto-resolved: `macos` uses the macOS UI lane; `ios` and `ipad` the simulator lane; `packages` and `build` the compile lane; `sh` and `all` the whole VM. `all` had no real invocation in the session transcripts, so it isn't worth a lane mix of its own. |
| May two jobs from one worktree overlap on one guest? | Auto-resolved: no. They share one synced checkout and one DerivedData folder. The second job goes to the other guest, or waits. |

## Executive Summary

Each Mac VM runs one job at a time, whatever the job is. A 20-second `build` waits behind a 40-minute UI run, an agent's own iPhone and macOS jobs queue behind each other, and when both VMs are busy `run.sh` waits on the first one only, even if the second frees up. On 2026-12-10 the logs showed 7.9 hours of waiting inside 24.1 hours of VM time, and twelve runs gave up with exit status 75.

This plan replaces the single lock with three lanes per VM: one macOS UI run, one simulator run and one compile job, so up to three jobs overlap on a VM. `sh` and `all` still take the whole VM. `run.sh` polls both VMs while it waits and starts on whichever has the lane free first. `packages` learns to run one package with a filter, so the most common use of `sh` (a targeted `swift test`) stops needing a whole VM. Branches that still carry the old scripts are blocked from the VMs with exit status 75 until they take `main`.

Lanes follow what the jobs actually share. The macOS app has one GUI session and one sandbox container. The simulator presets share one booted simulator. Compiling shares only CPU and memory. Six cores and 16 GB are enough for one of each, not more, and the guests have no disk to spare for a second simulator. The plan doesn't make any single test run shorter: `--changed` and the full suites get shorter through plans 63 and 65. It removes the waiting around them.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| One `lockf` lock per guest for every preset (`guest-run.sh` lines 42-54). One job per VM. | Three lanes per guest: macOS UI, simulator and compile, one job in each. Up to three jobs per VM. | Compile jobs stop waiting behind UI runs, and macOS and iPhone runs stop waiting behind each other. |
| `sh` and `all` hold the one lock like any other job. | `sh` and `all` hold all three lanes, and a waiting one closes its guest to new jobs so it can't be starved. | Arbitrary commands may use the GUI session, any simulator or the app's container. |
| The build step of a UI job runs under the job's lock. | Every build step holds the compile lane and runs at lower CPU priority. | At most one compile per guest, and UI tests keep the CPU. |
| `packages` always runs all four packages. Targeted package tests go through `sh` (about a third of `sh` use). | `packages` with no arguments is unchanged. With a package name and `swift test` arguments it runs that package only. | Targeted package tests use the compile lane, not the whole VM. |
| When every guest is busy, `run.sh` waits on the first reachable one only (lines 104-111). | `run.sh` polls every listed guest until `HEALTHTRACKER_MAC_WAIT` runs out and starts on the first with the lane free. | A free guest is never left idle while a job waits on the other. |
| `run.sh` probes a guest's lock, syncs, then takes the lock in a later step (lines 95 and 178). Two jobs started together can pick the same guest. | A probe is only a hint. The job takes its lane without waiting, and a job that loses the race goes back to polling both guests. | Losing a race costs seconds, not a wait behind the winner. |
| The sync runs before any lock (line 126). It can rewrite a checkout that another job from the same worktree is building. | The sync and the job both hold the checkout's lock. A sync never writes into a checkout while a job runs in it. | A build must see one consistent tree. |
| Cleanup "runs under the lock, so never beside another job" (lines 63-64) and protects checkouts by age. | Cleanup has its own lock and never removes a checkout, or its DerivedData, whose lock is held. | Three jobs now run beside it. |
| Every job closes system alerts by killing `UserNotificationCenter`. | Only macOS UI and whole-VM jobs do. | A compile job mustn't touch the GUI session during another job's macOS run. |
| Every branch's copy of the scripts agrees on one lock file. | Old scripts are blocked: they find the guest "not provisioned" and exit 75. | An old job would delete app data or shut down the simulator under a new job, and that looks like a flaky test. |
| The docs say to free a stuck lock with `pkill xcodebuild` (`docs/mac-vm.md` lines 260-262). | Each lane records its holder, and the docs say how to stop that one job. | `pkill xcodebuild` would now kill up to three jobs. |

### Background

**What jobs share on a guest today** (read from the scripts and the guests on 2026-12-10):

- `~/healthtracker-jobs/<worktree name>`: one synced checkout per worktree. Its DerivedData is in Xcode's default location, keyed by the checkout's path (`guest-run.sh` passes no `-derivedDataPath`), so different worktrees can build at the same time and one worktree can't build twice at once. `build/` and the generated project are gitignored, so the sync leaves them alone.
- The macOS app's sandbox container, `~/Library/Containers/ca.furrypaws.healthtracker`, which `macos` deletes before testing. The app is sandboxed (`Config/HealthTracker.xcconfig`), and the unit tests are hosted by the app (`project.yml`, `TEST_HOST`), so on macOS they launch it in the GUI session and use the same container. They stay in the macOS UI lane.
- One booted simulator. `ios` and `ipad` shut down every other booted simulator and uninstall the app before testing. They never need the guest's display.
- The cleanup step, which removes old checkouts, orphaned DerivedData and unused simulator data.
- The package tests share nothing: they use unique temporary folders, a recording Spotlight index and their own defaults suite, and the packages have no remote dependencies.

**The guests.** Both were reachable and idle. Each has 6 cores, 16 GB, a 114 GiB disk with 25 GiB free (exactly the cleanup floor), and about 47% of memory in use when idle with one simulator booted, with some swap already in use. The iPhone 17 simulator holds 5.0-7.8 GB and the iPad Pro simulator 10.7-14.3 GB. That is why the simulator lane has one slot: a second simulator would cost disk the guests don't have. With one slot, "its own simulator" needs no new device. The existing iPhone 17 belongs to the simulator lane, and only the lock kept iPhone jobs from running beside macOS jobs.

**Use.** In the session transcripts (relative shares; they contain duplicates), `macos` is about 35% of VM invocations, `sh` 24%, `ios` and `ipad` together 25%, `build` 9% and `packages` 6%. `--changed` was used in 51 of 1,373 UI test invocations (4%). Agents often pin a guest with `HEALTHTRACKER_MAC_HOSTS` and set `HEALTHTRACKER_MAC_WAIT`, so both must keep working.

**What this plan can't do.** macOS UI runs stay at one per VM (one GUI session), so they remain the busiest lane. Plan 65's research estimates the full gate suite at about 22-25 minutes on macOS and 38-42 minutes on iPhone in CI even after combining launches, so full UI runs stay long. `--changed` runs took 31-53 minutes on the VMs because the selection fell back to every gate test. Plan 63 changes that fallback, and its time cap is still open with the user. Nothing here promises a duration for any test run.

**Constraints.** No new VMs, no self-hosted runners, no recurring fees. The guests keep macOS's bash 3.2, so the guest scripts use no bash 4 features. `lockf` is the only lock tool: it has no shared mode and no queue.

## Architectural Approach

```mermaid
flowchart LR
    R[run.sh on the Linux VM] -->|poll both, take the first free lane| G1
    R --> G2
    subgraph G1[utm-mac-1]
        direction TB
        M1[macOS UI lane: macos]
        S1[Simulator lane: ios, ipad]
        C1[Compile lane: packages, build, every build step]
        W1[Whole VM: sh, all = all three lanes]
    end
    subgraph G2[utm-mac-2]
        direction TB
        M2[macOS UI lane]
        S2[Simulator lane]
        C2[Compile lane]
        W2[Whole VM]
    end
    O[Old-script branch] -.->|not provisioned: exit 75| G1
```

### Lanes on a guest

**Objective**: let jobs that share nothing overlap, and keep jobs that share something apart.

Each guest has three lane locks, kept in one folder under `~/healthtracker-jobs` (outside every checkout, so a sync never touches them), plus one lock per checkout.

- **macOS UI lane** (`macos`): the GUI session, the app's container and the alert clearing. One job.
- **Simulator lane** (`ios`, `ipad`): the booted simulator. One job. The presets keep shutting down other booted simulators and uninstalling the app; inside the lane that is safe.
- **Compile lane** (`packages`, `build`): one job. A UI job also takes this lane for its build step and releases it before testing, so a guest never compiles twice at once. Every build step runs at lower CPU priority (`nice`), so a compile burst takes the cores that the running UI tests leave.
- **Whole VM** (`sh`, `all`): all three lanes, always taken in the same order (macOS UI, simulator, compile). A UI job takes its own lane before the compile lane, which fits that order, so no two jobs can wait on each other.
- **Checkout lock**: held by the sync and by the job. One job per worktree per guest.

A whole-VM job must not be starved by a steady stream of lane jobs. Once it has chosen a guest it closes that guest to new jobs (a gate that every job passes before taking a lane), waits for the running jobs to end, then runs. It chooses the reachable guest with the fewest running jobs. The other guest keeps serving lane jobs meanwhile.

Each lane records who holds it (worktree, preset, process and start time) in a small file beside the lock. `run.sh` uses it for its "busy" message, and the docs use it for stuck jobs.

The lane limits are constants in one place in `guest-run.sh`.

### Choosing and waiting across both guests

**Objective**: start on whichever guest can run the job first, and give up cleanly.

`run.sh` keeps one deadline, `HEALTHTRACKER_MAC_WAIT` seconds from its start (default 1800, as now). Until then it repeats, about every 10 seconds:

1. Ask every listed guest whether it is provisioned for lanes, whether the job's lane and this worktree's checkout are free, and (for `macos` and `all`, as now) whether the display works. This is a hint only.
2. For the first guest that looks free: sync under the checkout lock, then start the job, which takes its lane without waiting. If another job got there first, the guest answers "busy" and `run.sh` goes on polling. When more than one guest looks free, prefer listed order.
3. Print who holds the lane when a guest is busy, once per change, not on every poll.

Exit status 75 keeps its meaning: nothing ran, push and let CI test it. It is returned at once when no listed guest is reachable and provisioned (or, for `macos` and `all`, none has a working display), as now. It is returned at the deadline when no lane came free, and when the sync fails or the connection drops. A UI job that holds its lane and is still waiting for the compile lane at the deadline also gives up with 75 before running anything. A job's own status 75 is still reported as 1.

`HEALTHTRACKER_MAC_HOSTS` still limits and orders the guests tried. With one guest listed, the job waits for that guest only.

### Syncing and cleanup beside other jobs

**Objective**: keep the sync and the cleanup safe now that they no longer run alone.

- The sync takes the checkout's lock on the guest for as long as it writes (for example by wrapping the guest's rsync in `lockf`). If a job is running in that checkout, the guest counts as busy for this worktree and `run.sh` tries the other guest.
- Cleanup takes its own lock and is skipped when another job's cleanup is running. It never removes a checkout whose lock is held, nor that checkout's DerivedData, whatever its age. The existing rules stay: 3 days unused, the 25 GiB floor, never one used in the last hour, never the job's own. Its count of checkouts ignores the lock and marker folders.
- Simulator cleanup stays as it is: it only erases shut-down simulators that no preset uses.
- Closing system alerts moves to the macOS UI and whole-VM jobs. Turning crash report dialogs off stays in every job.

### `packages` for one package

**Objective**: give targeted package tests a preset in the compile lane.

`packages` with no arguments runs the four Apple-only packages, as now. With arguments, the first names one of those packages and the rest go to `swift test` (for example a `--filter`). Warnings still fail the build. An unknown package name is a usage error. `run.sh` and the docs show the form, and CLAUDE.md's VM lines point agents to it instead of `sh swift test …`.

### Blocking old scripts

**Objective**: stop a job from a branch with the old scripts from running beside lane jobs.

Each worktree runs its own copy of `guest-run.sh`, so an old copy ignores the lanes. The old `run.sh` only uses a guest that has the file `~/healthtracker-jobs/.ready`. The new `setup-guest.sh` writes a new marker for lanes and replaces the old one with a folder of the same name. The old check then fails ("up but not provisioned"), the old `run.sh` exits 75, and an old `setup-guest.sh` can't write the old marker back. The switch waits for a running old job to finish by taking the old lock first. The new `run.sh` only uses guests with the new marker.

The old message tells the reader to run `provision.sh`. Doing so from an old branch fails at its last step and changes nothing, which is the point of the folder. `docs/mac-vm.md` says what the message means and that the fix is to take `main`.

### `--changed` wording

**Objective**: keep `--changed` tied to the selection script without describing its rules.

`guest-run.sh` already hands the changed files to `.github/scripts/ui-test-selection.sh`, so plan 63's core tier applies on the VMs the moment it merges, whichever plan lands first. The comments and messages in `run.sh` and `guest-run.sh` and the text in `docs/mac-vm.md` that say "every gate test" are reworded to say the run selects as a PR would, without naming the fallback. This plan doesn't edit the selection script.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A simulator job disturbs a macOS UI run**: a crash report from a simulator draws a system alert over the Mac app's toolbar (the case `guest-run.sh` already describes), and the two runs have never overlapped before.
    - **Mitigation**: crash report dialogs stay off in every job. Self Validation runs a macOS and an iPhone selection together and compares with solo runs. See the fallback under Implementation Risks.
- **Compile bursts add timeouts to macOS UI tests**: those tests are already noisy on the VMs (85 of 234 logged assertion failures were menu or notification timeouts).
    - **Mitigation**: lower priority for every build step, one compile per guest, and the same solo-against-overlapped comparison.
- **Clipboard cross-talk**: the Mac app and its tests use the system clipboard, and the simulator has its own. Whether a headless simulator shares the Mac's clipboard was not tested.
    - **Mitigation**: the overlap trial includes a clipboard test on both platforms at once.
- **Memory**: a macOS run, a simulator run and a cold build together may push a 16 GB guest into swap.
    - **Mitigation**: one job per lane, never two compiles. The trial records swap use before and after.
- **Disk**: both guests are at the 25 GiB floor, and up to three checkouts are now protected from cleanup at once.
    - **Mitigation**: no new simulators. Cleanup warns, as now, when it can't reach the floor. Nothing else changes about disk.
- **No queue**: `lockf` and polling give no first-come order, so a job can be overtaken by a later one.
    - **Mitigation**: accepted, as today. Whole-VM jobs get the gate so they can't be starved.
- **A dropped connection leaves a job holding a lane**, as it can hold the lock today.
    - **Mitigation**: the holder file names the process, and the docs say how to stop that one job.
</details>

<details>
<summary>Implementation Risks</summary>

- **The overlap trial shows two lanes interfering**: a test passes in every solo run and fails in two or more of three overlapped runs.
    - **Mitigation**: ship with those two lanes made exclusive of each other on a guest (a change to the constants), say so in the PR body and the docs, and open an issue with the measurements. Don't widen any lane beyond the approved model.
- **The change can't be verified in CI**: CI skips the Apple jobs for changes under `scripts/mac-vm/` and has no shell lint.
    - **Mitigation**: `shellcheck` and `bash -n` locally, and the live trials in Self Validation on the VMs. The PR body lists what was run and what is unverified.
- **Verifying needs the VMs other agents are using**, and switching a guest to lanes blocks old-script branches from it.
    - **Mitigation**: switch and trial on one guest first while the other keeps serving old branches. Switch the second when the PR merges.
- **Bash 3.2 and nested locks** are easy to get wrong.
    - **Mitigation**: one fixed lock order, one place that takes locks, and trials for every lane pair.
</details>

<details>
<summary>Integration Risks</summary>

- **In-flight branches lose the VMs** until they take `main`, and merging `main` into a ready PR restarts its CI run.
    - **Mitigation**: this is the user's choice. Draft PRs can take `main` cheaply. Ready PRs fall back to CI, as exit status 75 always meant.
- **Plan 63 lands before or after this one**.
    - **Mitigation**: neutral wording, and no shared file.
</details>

## Success Criteria

### Primary Success Criteria
1. On one guest, a `macos` job, an `ios` job and a `build` job from three worktrees run at the same time and each gives the result it gives alone.
2. A `build` or `packages` job started while both guests run UI tests starts without waiting for a UI run to end.
3. With the needed lane busy on both guests, a waiting job starts on whichever guest frees first, including the second one listed.
4. Two `macos` jobs never overlap on a guest, nor two simulator jobs, nor two compiles, nor two jobs from one worktree. No sync writes into a checkout while a job runs in it.
5. `sh` and `all` run with nothing else on their guest, and a waiting one starts once the jobs that were running end.
6. `packages` with a package name and filter runs only those tests, in the compile lane. `packages` alone is unchanged.
7. A job from a checkout with the old scripts exits 75 on a switched guest and runs nothing.
8. Exit status 75, `HEALTHTRACKER_MAC_WAIT`, `HEALTHTRACKER_MAC_HOSTS` and every preset name behave as documented before, apart from the lanes.
9. Cleanup never removes a checkout whose job is running.
10. `shellcheck` reports nothing new for the four scripts, and `docs/mac-vm.md` and CLAUDE.md describe the lanes.

## Self Validation

This plan changes no app UI, so there are no screenshots or videos. UI evidence: None.

Run these after the work, from the Linux VM, with one guest switched to lanes (pin it with `HEALTHTRACKER_MAC_HOSTS`) until step 9. Use two or three worktrees of the branch so the jobs have different checkouts. Keep each command's output with timestamps; the PR body quotes the lines that show a start or an end.

1. Run `shellcheck` and `bash -n` on `run.sh`, `guest-run.sh`, `setup-guest.sh` and `provision.sh`. Run `scripts/mac-vm/run.sh` with no arguments and confirm the usage text names the lanes and the `packages` form.
2. Overlap: start `macos -only-testing:HealthTrackerUITests/SmokeTests` from one worktree, `ios -only-testing:HealthTrackerUITests/SmokeTests` from a second and `build` from a third, all pinned to the one guest. Confirm from the timestamps that all three ran at once and all passed.
3. Interference: run `SmokeTests` plus `QuickLoggingTests` (it holds the Log's copy and paste tests) on macOS and on iPhone, three times solo and three times overlapped with each other and a `build`. Record the durations and failures, and swap use before and after (`sysctl vm.swapusage`). `QuickLoggingTests` has a test that has failed often in CI, so judge every failure against the solo runs. Apply the fallback rule from the risks section if a test fails only when overlapped.
4. Exclusion: start two `macos` jobs from two worktrees on the one guest and confirm the second starts only after the first ends. Repeat with `ios` and `ipad`, and with two `build` jobs.
5. One worktree: start `build` twice from the same worktree pinned to the one guest and confirm the second waits and that its sync starts after the first job ends.
6. Whole VM: while a UI job runs, start `sh sleep 60`, then a `build` from another worktree. Confirm `sh` starts when the UI job ends and the `build` doesn't start on that guest before `sh` has finished.
7. Deadline: with the macOS lane busy, run a `macos` job with `HEALTHTRACKER_MAC_WAIT=20` and confirm exit status 75 shortly after 20 seconds, with the "nothing was run" message and no test output.
8. `packages`: run `packages HealthStore --filter Backup` while a UI job runs and confirm it ran at once and only HealthStore's matching tests. Run `packages` alone and confirm all four packages ran. Run `packages NoSuchPackage` and confirm a usage error.
9. Both guests: switch the second guest. Hold the macOS lane on both with jobs of different lengths, the shorter on the second-listed guest, then start a third `macos` job with no pin. Confirm it starts on the second-listed guest when that one frees. Start `ios --changed` and `macos --changed` together from one worktree and confirm they run on different guests at once.
10. Old scripts: from a checkout of the commit before this change, run `scripts/mac-vm/run.sh build` and confirm exit status 75 and that nothing ran on either guest. On a guest, confirm the old marker is a folder and the new one a file.
11. Cleanup: read a job's cleanup lines from a run that overlapped another job and confirm the other job's checkout was kept. With a job running, confirm on the guest that its checkout's lock is held and its holder file names it.
12. Stuck job: start a long job, kill `run.sh` on the Linux side, then follow the docs' steps to find and stop that job on the guest. Confirm its lane frees and a job in another lane was untouched.
13. Read `docs/mac-vm.md` and CLAUDE.md's VM lines against the behaviour seen above and fix any line that no longer matches.

## Documentation

Does this plan need to update the documentation or the agent instructions? Yes.

- `docs/mac-vm.md`: "How it fits together" (lanes, polling both guests), "Running jobs" (the `packages` form, which presets overlap, one job per worktree per guest, neutral `--changed` wording, a table of solo against overlapped times from Self Validation), "Cleanup" (its own lock, in-use checkouts), the exit status table, and "Troubleshooting" (stopping one stuck job in place of `pkill xcodebuild`; what "not provisioned" means for a branch with the old scripts).
- `CLAUDE.md`: the Mac VM bullets. Replace "One job runs per VM at a time" with the lanes, name the `packages` form for targeted package tests, and keep the exit status 75 rule.
- `README.md`: change a Mac VM line only if it becomes untrue. None is expected to.
- The header comments of `run.sh` and `guest-run.sh`, which are the scripts' usage text.

## Resource Requirements

### Development Skills
- Shell scripting for bash 3.2 on macOS and bash 5 on Linux, including `lockf`, `rsync` and SSH.
- `xcodebuild`, `simctl` and how XCTest uses the GUI session and simulators.

### Technical Infrastructure
- `utm-mac-1` and `utm-mac-2`, reachable over SSH. Without them nothing here can be verified.
- `shellcheck` on the Linux VM (installed).
- No new dependency, no new simulator, no change to the guests' size.

## Integration Strategy

- Switch one guest to lanes from the PR branch for the trials, and leave the other serving branches with the old scripts. Switch the second guest when the PR merges. A guest is switched by running `provision.sh` for it from the new scripts.
- To go back, restore the old marker on a guest by hand (remove the folder, write the file) and remove the new one. The docs record this.
- The PR changes only `scripts/mac-vm/`, the docs and CLAUDE.md, so CI runs neither the `linux` job nor the Apple jobs. The PR body's Verification section lists the Self Validation results and says the change was verified on the VMs only. Screenshots: None.
- No ordering with plans 63, 65 or 66. Plan 63's selection takes effect on the VMs when it merges.

## Notes

- This plan makes no test run shorter. It removes waiting: compile jobs behind UI runs, iPhone runs behind macOS runs, and jobs waiting on one guest while the other is free. Whether agents then prefer `--changed` to hand-picked classes depends on plans 63 and 65.
- macOS UI stays at one run per VM and is the most used preset, so it is the lane most likely to queue after this change.
- The tooling has no place in the app's changelog: use a commit type that release-please leaves out, such as `chore(mac-vm)`, and keep the title to 64 characters.
- Not included: a second simulator per VM, xcodebuild's parallel testing, a shared compilation cache, a status command, a queue with first-come order, and any change to test selection or test content.

## Task Dependencies

```mermaid
graph TD
    001[Task 01: Lanes in guest-run.sh] --> 004[Task 04: Validate on the VMs]
    002[Task 02: Switch marker in setup-guest.sh] --> 004
    003[Task 03: run.sh polls both guests] --> 004
    004 --> 005[Task 05: Document the lanes]
```

Tasks 01 and 03 share the lane protocol written in task 01, so they run in parallel without a hard dependency.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Scripts
**Parallel Tasks:**
- ✔️ Task 01: Lanes, checkout lock and cleanup in guest-run.sh
- ✔️ Task 02: Switch a guest to lanes in setup-guest.sh
- ✔️ Task 03: run.sh polls every guest and starts on the first free lane

### ✅ Phase 2: Live validation
**Parallel Tasks:**
- ✔️ Task 04: Validate the lanes on the real Mac VMs (depends on: 01, 02, 03)

### ✅ Phase 3: Documentation
**Parallel Tasks:**
- ✔️ Task 05: Document the lanes in docs/mac-vm.md and CLAUDE.md (depends on: 04)

### Execution Summary
- Total Phases: 3
- Total Tasks: 5

### Progress (2026-12-10)

- Phase 1 complete. Phase 2 (task 04) ran Self Validation steps 1, 2, 4-8 and 10-12 on `utm-mac-2`, all as expected. Step 3 (interference) and step 9 (both guests) are pending: `utm-mac-1` is draining jobs started by the old scripts before its lanes open. With the coordinator's agreement, the PR merges first to shorten the time other branches get exit 75, and steps 3 and 9 follow.
- Phase 3 (task 05) is done apart from the solo-vs-overlapped timing table (`<!-- lane timings -->` in `docs/mac-vm.md`), which needs step 3's numbers.
- Code review gate: `{"kind":"skipped","reason":"no-reviewer-candidate"}`. The headless `claude` session couldn't write its readiness file, and no other harness is installed. A separate subagent reviewed the diff instead: no critical or major findings, and two minor ones (`.changed-files` written outside the checkout lock; a busy-checkout sync ending the wait early), both fixed.
- A follow-up PR adds the timing table and archives this plan.

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-11

### Results
Each Mac VM now runs up to three jobs at once, one per lane: macOS UI, simulator and compile. `sh` and `all` take the whole VM through a gate. A per-checkout lock covers both the sync and the job. `run.sh` polls every guest until one deadline, `packages PKG [ARGS]` runs one package, and branches with the old scripts get exit 75. The scripts, docs and CLAUDE.md shipped in #294. This follow-up adds the timing table. Both guests run lanes. Self Validation steps 1-13 were run on the VMs; the results are in #294 and its follow-up.

### Noteworthy Events
- Code review gate result: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex/cursor/gemini/copilot/opencode not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. ..."}` (detail shortened; the headless claude session wasn't allowed to write its readiness file). As agreed with the coordinator, a separate subagent reviewed the cumulative diff instead. It found no critical or major issues and two minor ones, both acted on: `.changed-files` is now written under the checkout lock, and an rsync refused by the checkout lock counts as a lost race. A third note (timing table pending) is resolved here.
- Switching `utm-mac-1` while another agent's old-script jobs were queued on the old lock showed that taking the old lock once wasn't enough. `setup-guest.sh` now swaps the marker first, then waits until every old job (queued ones too) has ended before writing `.lanes/ready`.
- `utm-mac-2` had a stuck `universalAccessAuthWarn` dialog that failed every macOS UI run with "Not hittable". `pkill -x universalAccessAuthWarn` over SSH cleared it, and that is now in the docs.
- Interference (step 3): no test failed only when overlapped. The macOS menu-open timeouts in `LoggingFlowTests` and `BarcodeTests` fail in every VM run, alone or beside an iPhone run, and pass on CI. They are VM-side, not lane interference, so the lanes stay as approved.
- The PR merged before steps 3 and 9 finished, as agreed with the coordinator, to shorten the time other branches got exit 75. Both passed afterwards.

### Necessary follow-ups
- The VM-only macOS menu-open timeouts (`LoggingFlowTests.testFileMenuOpensNewItemForms`, `BarcodeTests.testCorrectionAppliesAndUndoes`, `BarcodeTests.testFoodDataSourcesCreditsBarcodeSources`) need their own investigation. Reported to the coordinator; not filed by this plan.
