# UI tests

The UI tests in `HealthTrackerUITests/` drive the real app on macOS and in the iPhone and iPad simulators. They are slow, so CI runs only the ones a change can reach. This page covers the two kinds of UI test, the launch arguments that set the app up, how a run chooses its tests, and the tables that keep the runs short.

`.github/scripts/ui-test-selection.sh` turns the rules below into `xcodebuild` arguments, for CI and for the [Mac VM](mac-vm.md) presets alike.

## Gate tests and evidence tests

A UI test is one of two kinds.

- A **gate test** checks behaviour. A failure blocks the pull request.
- An **evidence test** only takes screenshots of an appearance or a state, such as dark mode, larger text, or an empty or denied state. It asserts nothing a gate test or a package test doesn't. Its name starts with `testEvidence`.

Everything without the prefix is a gate test, so a test is never left out of a full run by accident.

An evidence test launches once per seed and switches the colour scheme in place with `setAppearance(_:in:)` in `UITestSupport.swift`. Never relaunch only to change the colour scheme. Larger text keeps its `-UIPreferredContentSizeCategoryName` launch argument, because SwiftUI can't change what UIKit draws. On iOS a sheet that is already open keeps its scheme, so switch before presenting it, or present it again.

## Launch arguments

UI tests launch the app with `-ui-testing YES`, which uses an in-memory store and skips the welcome, tips and What's New. Other arguments set up a state. The table lists the ones most tests use. The rest are read in the app's code, starting with `HealthTracker/App/UITestSeed.swift`, and set by the tests in `HealthTrackerUITests/`.

| Argument | What it does |
| --- | --- |
| `-ui-appearance dark` | Dark mode, for screenshots |
| `-seed-quick-logging YES` | Realistic sample foods and meals |
| `-seed-duplicate-foods YES` | A library with likely duplicates |
| `-seed-recipes YES` | Sample recipes |
| `-seed-restaurant-menu YES` | A saved sample restaurant menu |
| `-seed-empty-meals YES` | A breakfast and lunch logged today |
| `-seed-today-inspector YES` | A breakfast and lunch logged today, for *Today*'s inspector |
| `-seed-today-protein-goal <grams>` | A *Protein Goal* from today |
| `-seed-today-sodium-limit <milligrams>` | A *Sodium Limit* from today |
| `-seed-trends YES` | About seven months of weigh-ins, meals, goals and *Active Energy* |
| `-seed-long-history YES` | Weekly weigh-ins over the two years before that |
| `-seed-sample-data YES` | Three weeks of sample data |
| `-seed-reminders YES` | Breakfast and Weight reminders on |
| `-reminder-permission granted\|denied\|revoked` | Answers the notification permission from a stub instead of the system alert |
| `-open-reminder breakfast\|lunch\|dinner\|weight` | Delivers a reminder tap at launch |
| `-open-reminder-in-background`, with the same values | Delivers it the first time the app goes to the background |
| `-ui-test-backups YES` | Export and restore use a temporary folder instead of the system panels |
| `-fake-health YES` | Uses the fake Apple Health gateway instead of HealthKit |
| `-fake-health-connect-delay <seconds>` | Holds the fake in the connecting state |
| `-fake-health-profile YES` | Gives the fake a birth date, sex and height |
| `-show-welcome YES`, `-show-tips YES`, `-show-whats-new YES` | Shows the welcome, the tips or What's New, which UI tests otherwise skip |
| `-icloud-check arrives\|none\|waiting` | With `-show-welcome YES`, scripts the first launch's check of iCloud |
| `-icloud-sync <state>` | Scripts the iCloud sync status: `completed`, `syncing`, `first-sync`, `waiting`, `offline`, `not-signed-in`, `storage-full` or `not-accepted`. The default is `off`. A running test can switch the state with a Darwin notification (`ICloudSyncMonitor.swift`). |
| `-stub-label-scanner YES` | Scans without a camera or model. It also stubs recipe import's page download, and restaurant menu import's page loading, with sample pages. |
| `-stub-label-ocr-text YES` | Gives the stub sample OCR text, so the flags that come from the label's text show |

Don't send keyboard shortcuts with `typeKey` on iPad. After one, the simulator acts as if a hardware keyboard were attached, for every later test in the run: number pads float over the form, and the first tap outside one only closes it. Check shortcuts on iPhone and on the Mac.

A UI test sets `SIRI_NEW_FOOD=<name>` in the app's environment to check the *New Food* form that Siri opens.

## Which tests a run chooses

| Run | macOS and iPhone | iPad |
| --- | --- | --- |
| Ready pull request | Unit tests, `SmokeTests`, the gate classes the changed files reach up to the time cap, and the evidence tests of the UI test classes the pull request changes | Not run |
| Draft pull request | Not run | Not run |
| Pull request with the `ui-evidence` label | Everything | The full iPad list |
| Push to `main` | As for a pull request but with no evidence tests, from the files changed since the newest passing `main` run. Every gate test when those files can't be listed. | Not run |
| Every 4 hours, when `main` changed | Every gate test, no evidence tests, quarantined tests non-blocking | Not run |
| Nightly, or a manual run | Everything | The full iPad list |

### How a pull request's gate tests are chosen

The map (`gate_map` in `ui-test-selection.sh`, kept by hand) takes each changed path to the gate classes that reach it. Each line is `PREFIX Class...`, `PREFIX smoke`, `PREFIX core` or `PREFIX all`.

1. A pull request always runs the unit tests, `SmokeTests` and the classes of any changed `HealthTrackerUITests` file.
2. When a changed path reaches `core`, it also runs the **core set**: `SmokeTests`, `LoggingFlowTests`, `AddFoodTests` and `TodayTests`.
3. It then adds the mapped classes one at a time, most relevant first, while their seconds in `ui-test-durations.txt` fit the **cap** of 450 seconds. That is about 9 to 11 minutes of tests.
4. A class that doesn't fit is deferred to the next full run on `main`. The `changes` job's step summary names each deferred class.

What the map sends where:

- **Every gate test:** only `HealthTrackerUITests/UITestSupport.swift`, and the `ui-evidence` label.
- **The core set:** HealthStore, the app shell, `Shared`, `Sections`, `Inspector`, `Settings`, `Today`, `project.yml`, `Config/`, the workflows, and any path the map doesn't list.
- **`SmokeTests` only:** docs, HealthCore, the unit tests, the watch app, the map files and `scripts/check-ui-test-map.sh`.

Because an unlisted path reaches the core set, a new test class needs no map entry. A new feature folder does need one, or every change in it runs the core set.

A renamed file counts under both names. A narrow run fails if it ran no test at all.

### Check the map before you push

Run `scripts/check-ui-test-map.sh` before pushing a change to the map, a UI test class or a feature folder. It takes about a minute, and CI's `changes` job runs it too. It checks that every map entry matches a tracked path and names a class that exists, that the durations table and the quarantine list are valid, and it runs the map's own fixtures. A folder with no entry only warns.

### Get screenshots of everything

Add the `ui-evidence` label to run every evidence test, the full iPad list and every gate test. Use it to get iPad screenshots, or when a pull request changes a screen without changing its test class.

Adding a label doesn't start a run, so re-run the workflow afterwards. The label is read when the run starts, and it doesn't make a draft run the Apple jobs. Add it once, when the code is final, and remove it after.

In such a run, the macOS screenshots of evidence tests are in the `ui-media` artifact's `macos-evidence/` folder.

### Quarantine

`.github/scripts/ui-test-quarantine.txt` lists tests known to fail on unchanged `main`, one `Class/test #ISSUE` per line. Blocking runs skip them. A separate, non-blocking step runs them in every run of all the gate tests (4-hourly, nightly, manual and `ui-evidence` runs), and in a pull request that changes that test's file. It reports a failure as a warning only.

A failed test is a flake only with a link to a run on `main` where the same test failed without your change. Without that link, the failure is yours.

- A test **joins** the list through a pull request that links the failed `main` run and the tracking issue.
- A flaky test can join too: one that failed and then passed on the same app code in any CI run (a retry in the same job, or a re-run), with that evidence in its tracking issue.
- A test **leaves** it through a pull request that links non-blocking runs where it passed. That pull request also raises the class's line in the budget file.

## Shards

A run of every gate test takes about 50 minutes of iPhone tests on one runner. So it runs as two shards, `iOS Simulator (iPhone 1/2)` and `(iPhone 2/2)`, on two runners in parallel. A pull request that isn't a full run has one iPhone job, kept short by the cap.

- The `changes` job asks `ui-test-selection.sh --shard-count` how many shards a selection needs. It adds up the seconds in `.github/scripts/ui-test-durations.txt` for the classes the run includes. A full run from 900 seconds is two shards.
- Each shard runs `ui-test-selection.sh --shard K/N ios`. Classes go longest first onto the lighter shard, and the unit tests go with one of them. Every class is in exactly one shard.
- A class the table doesn't list counts as 60 seconds and is dealt out by name, so a new class always runs.
- Each shard builds the app itself, in about 2 minutes. Building once and sharing the build would put a build job before both shards, which costs more than building twice in parallel.
- Artifacts are named per shard: `xcresults-ios-1`, `ui-media-ios-1`, `hang-diagnostics-ios-1`, and the same with `-2`.
- `scripts/mac-vm/run.sh ios` still runs all the iPhone tests on one VM.

## Time budget

Every launch of the app costs time, so CI reports each UI test class against a budget. The report never fails a run.

Each macOS and iPhone job adds a "UI test budget" table to its job summary. For every class it shows the gate seconds, the class's budget, the app launches, the launch budget and the evidence seconds. A class over its seconds or its launches is marked `over` and gets a warning annotation. A class with no line in the budget file shows `no budget`.

`.github/scripts/ui-test-budget.txt` holds one line per class: seconds and launches for macOS, then for the iPhone.

- A class's **seconds** are the slowest measured full run plus 15%, rounded up to 5 seconds.
- Its **launches** are the measured count, exactly, because launches don't depend on runner speed. A retried test counts the launches of its last run, and `testEvidence` tests don't count.

A launch-budget warning means a test now launches the app more often than planned. Add the check to an existing flow with the same launch settings, or raise the line on purpose. A new class needs a line.

## Refresh the tables

To refresh `ui-test-durations.txt` and `ui-test-budget.txt`:

1. Start a full run: `gh workflow run ci.yml --ref <branch>`.
2. Download the Test step logs of the macOS job and both iPhone shards:

   ```sh
   gh api --allow-escape-sequences repos/OWNER/REPO/actions/jobs/JOB_ID/logs
   ```

3. Run `.github/scripts/ui-test-durations.sh LOG...` for the durations table, and `.github/scripts/ui-test-budget.sh macos|iphone LOG...` for the budget comparison.

Use at least two full runs and take the slowest. `ui-test-durations.sh --check` fails if the table names a class that no longer exists.

## Related

- [Continuous integration](ci.md)
- [Mac VMs](mac-vm.md)
- [`AGENTS.md`](../AGENTS.md#tests-and-ci), for the rules a new UI test must follow
