# Continuous integration

CI builds and tests every pull request and every push to `main`. This page describes when it runs, the jobs, and what makes them fail. For which UI tests a run chooses, see [UI tests](ui-tests.md).

The workflow is `.github/workflows/ci.yml`. It uses no secrets and no signing identity. The repository is public, which keeps macOS runner minutes free.

## When it runs

| Trigger | What runs |
| --- | --- |
| A ready pull request | The Linux job, and one macOS job and one iPhone job with the tests the change reaches |
| A draft pull request | The `changes` and `linux` jobs only. Mark the pull request ready to run the Apple jobs. |
| A push to `main` | As for a pull request, from the files changed since the newest passing `main` run |
| Every 4 hours (00, 08, 12, 16 and 20 UTC), when `main` has changed | Every gate test |
| Nightly at 04:00 UTC | Everything, including evidence tests and the iPad |
| By hand: `gh workflow run ci.yml --ref <branch>` | Everything |

### Changes that skip the test jobs

The `changes` job decides what a run needs. The `linux` job and the Apple jobs are skipped when a change touches only docs (any `.md` file), plans (`.ai/`), `.claude/`, the Mac VM scripts (`scripts/mac-vm/`), the licence files, release and Renovate config, or the `pr-title.yml`, `release-please.yml`, `testflight.yml` and `cloudkit-schema.yml` workflows. The required check still passes.

- A pull request is judged over its whole diff.
- A push to `main` is compared with the newest passing `main` run, and runs every job if that comparison isn't available.
- A ready pull request also skips the Apple jobs for a commit that changes only such paths, when its newest green run (one whose macOS job ran) is an ancestor of the head. Any doubt runs the jobs.
- Nightly and manual runs never skip. A 4-hourly run skips its test jobs when `main` hasn't changed since the newest completed scheduled run.

## The jobs

### `linux`

Runs in the `swift:6.4` container. It runs `swift test -Xswiftc -warnings-as-errors` in `Packages/HealthCore`, and the UI text and UI pattern checks. It also runs `CloudKitSchemaTool check`, which fails when a field in `Packages/HealthStore/CloudKitSchema.ckdb` is unencrypted and not one of the allowed ones.

### The Apple jobs

The Apple jobs run in parallel on the GitHub-hosted `xcode-27` runner image. Each one uses `.github/actions/setup-xcode` to select Xcode 27.2, delete the unused tvOS and watchOS simulator runtimes, install XcodeGen and generate the project.

- **`macos`** runs the HealthStore, HealthSync, LabelScanning and HealthIntents package tests. Then it builds the `HealthTracker` scheme with `build-for-testing`, checks build warnings, and runs `test-without-building` (unit tests and UI tests) on macOS, with ad-hoc signing.
- **`simulator`** runs the same scheme on an iPhone simulator, unsigned. It picks the first iPhone on the newest iOS runtime, builds, checks warnings, boots the simulator, then tests. Failed tests are retried once, and each retried test is reported as a warning.
- **The iPad** runs only in a run of everything: the `ui-evidence` label, the nightly run and manual runs.

In a run of everything, the `macos` job runs the evidence tests in a step of their own after the gate tests, with its own time limit and result bundle. Slow or failed gate tests then don't hide what the evidence tests find.

The iPhone build also compiles the embedded Apple Watch app for the watchOS Simulator SDK, so a watch compile error or warning fails CI. No job runs the watch app, and no watchOS simulator runtime is needed.

After each build, `.github/scripts/check-app-bundles.sh` fails the job if the watch app carries a bundled data file, or if the iPhone or Mac app lacks its reference food and barcode files.

### The required check

`HealthTracker (iOS Simulator + macOS)` is the one required check. It passes when the jobs above passed or were skipped.

It also merges the jobs' `.xcresult` bundles into the `xcresults` artifact, and their screenshots and recordings into the `ui-media` artifact, in `macos/`, `macos-evidence/`, `ios/` and `ipad/` folders, for embedding in pull request descriptions. When the iPhone tests are split into shards, the folders are `ios-1/` and `ios-2/`.

Each job uploads its artifacts through `.github/actions/upload-diagnostics`, which tries once more after 30 seconds and only warns if both tries fail. Artifacts are for reading results, so a dropped upload never fails a job whose tests passed.

### Time limits

| Limit | macOS | Simulators |
| --- | --- | --- |
| Job | 70 minutes | 80 minutes |
| Test step | 35 minutes | 50 minutes |
| Job, in a run of every gate test | 150 minutes | 140 minutes |
| Test step, in a run of every gate test | 75 minutes | 100 minutes |
| Evidence step, in a run of everything | 40 minutes | None: part of the test step |

In December 2026, full runs took 48 to 53 minutes for the macOS gate tests, 20 to 22 for the macOS evidence tests, up to 72 for an iPhone shard and up to 63 for the iPad. Raise a limit, or split the work, before a normal run comes within 15 minutes of it.

When a macOS test step passes its limit, a later step stops the `xcodebuild` it left running, so the results of the tests that did run are uploaded.

The non-blocking quarantine step has 20 minutes. Each test has an XCTest execution time allowance of 5 minutes, or up to 10 for a test that sets a longer `executionTimeAllowance`. A test past its allowance fails with a spindump attached.

## Build warnings

CI fails on any build warning, so new code must build warning-free. There is no escape hatch.

- **Packages.** The package steps pass `-Xswiftc -warnings-as-errors`, so a warning is a compile error in the log, with its file and line.
- **The app.** The `macos` and `simulator` jobs read the warnings from their build's result bundle with `.github/scripts/check-build-warnings.sh`. Each warning is shown as an annotation on its file and line, and the *Check build warnings* step fails. It runs straight after the build, so a run with warnings stops there and reports no test results.
- **What doesn't count.** Runtime log lines such as `CoreData: warning: …`, and the `::warning::` lines CI writes itself for retried tests.

Locally, warnings stay warnings: Xcode and `swift build` don't fail on them. To see them as CI does, do one of these:

- Build clean and check Xcode's Issue navigator. Warnings only show when a file is recompiled.
- Run `swift build --build-tests -Xswiftc -warnings-as-errors` in a package.
- Run `scripts/mac-vm/run.sh packages` and `scripts/mac-vm/run.sh build`, which run CI's check on a macOS and an iPhone build. See [Mac VMs](mac-vm.md).

## When a full run fails

The nightly, 4-hourly and manual runs have their own concurrency groups, so they never cancel a `main` run or each other.

When one of them fails, or a push to `main` does, the `report` job opens a "Full CI run failed" issue, or comments on the open one. The comment names the kind of run. For a scheduled run it also links the commits since the newest scheduled run that passed, which are the suspects. Whoever fixes it closes the issue.

A pull request run doesn't prove that every screen works. It runs the tests its files reach, within a time cap. A regression in a class it didn't run merges, and the next full run on `main` finds it. This is an accepted trade-off for faster pull requests.

## Other workflows

- **`pr-title.yml`** checks that each pull request title is a conventional commit of 64 characters or fewer. Pull requests are squash-merged, so the title becomes the commit on `main`.
- **`release-please.yml`** keeps a release pull request open and tags a release when it is merged. See [Releases](releases.md).
- **`testflight.yml`** signs and uploads builds. Before the upload job, it calls `cloudkit-schema.yml`, and fails when CloudKit's Production schema doesn't have everything in the schema file or can't be checked. See [TestFlight](testflight.md).
- **`cloudkit-schema.yml`** compares Production with the schema file and keeps the "CloudKit Production schema is behind" issue. It runs on a push to `main` that changes the file, by hand (with `export`, it only saves one environment's schema as an artifact), and from `testflight.yml`. It never runs on a pull request. It imports into Development only. Its secrets are in the `cloudkit-schema` environment, which allows `main` only and needs no approval. See [step 9 of the TestFlight page](testflight.md#9-deploy-the-cloudkit-schema-to-production).

Lint workflow changes with `actionlint`. The `xcode-27` runner label is declared in `.github/actionlint.yaml`.

## Related

- [UI tests](ui-tests.md)
- [Mac VMs](mac-vm.md)
- [Releases](releases.md)
