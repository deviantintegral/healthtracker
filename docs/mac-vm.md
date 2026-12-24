# Mac VMs for the local loop

The Linux VM can't build Apple code, so without help every app change is
pushed untested and checked by CI, which takes 10–20 minutes per run. Up to
two macOS VMs in UTM on a Mac let the Linux VM build and test a change
before pushing. They speed up the edit, test and fix loop. They don't
replace CI, which still runs on every PR and is still the required check.

The VMs are optional and may be off. When none is reachable,
`scripts/mac-vm/run.sh` exits with status 75 and work falls back to pushing
for CI.

## How it fits together

```
Mac (UTM)                          Linux VM (Proxmox)
utm-mac-1 ── ssh -R 2222 ────────► localhost:2222 ─┐
utm-mac-2 ── ssh -R 2223 ────────► localhost:2223 ─┴─ scripts/mac-vm/run.sh
```

Each guest opens a reverse SSH tunnel to the Linux VM, so the Linux VM
reaches the guest's SSH on `localhost:2222` (`utm-mac-1`) or `2223`
(`utm-mac-2`). The guest connects out, so no firewall rules or bridged
networking are needed. The guest's key may only open that one listening
port on the Linux VM: it gets no shell there.

A guest runs up to three jobs at once, one in each lane:

| Lane | Jobs |
| --- | --- |
| `macos` | the `macos` preset (one GUI session, one app container) |
| `simulator` | `ios` and `ipad` (one booted simulator) |
| `compile` | `packages`, `build`, and the build step of `macos`, `ios` and `ipad` |

Each lane is a lock file in `~/healthtracker-jobs/.lanes` on the guest
(`macos.lock`, `simulator.lock`, `compile.lock`, plus `gate.lock` for whole-VM
jobs and `cleanup.lock`). While a job holds a lane, a `<lane>.holder` file
beside the lock names it (`worktree=NAME preset=PRESET pid=PID pgid=PGID
started=ISO`). Each checkout also has a lock, `checkouts/<worktree>.lock`,
so a worktree runs one job at a time on a guest. A guest is ready for lanes
when `.lanes/ready` exists.

`run.sh` polls every listed guest about every 10 seconds, and starts the job
on the first one whose lane for that preset (and whose checkout) is free. It
syncs the checkout to `~/healthtracker-jobs/<worktree name>` with rsync
(uncommitted changes included; gitignored files such as `.build` and the
generated project are neither sent nor deleted, so build caches persist),
then runs the preset there. If no guest has a free lane it keeps polling
for 30 minutes by default, one deadline across all guests.

`run.sh` also passes the host's commit (with `-dirty` when there are
uncommitted changes) to the build as `HEALTHTRACKER_GIT_COMMIT`, so Debug
builds on the VM show it.

## Sizing

Apple's macOS licence allows at most two macOS VMs per Mac. On an M2 Max
(12 cores, 64 GB), two guests with 6 cores and 16 GB each leave the host
32 GB. Give each about 120 GB of disk: macOS, Xcode, the Command Line
Tools, an iOS runtime (8 GB) and a watchOS runtime (several GB) use
about 50–55 GB, and DerivedData and simulators grow. Xcode takes about 4 GB when installed from a `.xip`,
which keeps Apple's APFS compression, and about 10 GB when copied as an
`Xcode.app`, which loses it. Don't try to re-compress a copied Xcode with
`afsctool`: on macOS 27 the kernel then refuses to load its binaries.

Apple Intelligence (Foundation Models) doesn't run in a macOS VM, so the
label scanning evaluation still needs a real Mac. The stubbed LabelScanning
tests run fine.

## One-time setup

Steps 1–6 are done by hand for each guest. After that, the Linux VM
provisions the guest itself. Take a UTM snapshot after step 6 if you want
to be able to return to a clean guest.

1. **Create the VM in UTM.** Virtualize, macOS, from a macOS 27 restore
   image. The guest can't run a newer macOS than the Mac. Use the sizing
   above. In the VM's settings, add a shared directory holding Xcode (see
   step 7). Finish Setup Assistant. Skip the Apple ID, and leave FileVault
   off: automatic login needs it off.
2. **Turn on Remote Login** in System Settings → General → Sharing.
3. **Turn on automatic login** for that user in System Settings → Users &
   Groups. UI tests need a logged-in GUI session after every reboot.
4. **Give the user passwordless sudo**:

   ```sh
   echo "$(whoami) ALL=(ALL) NOPASSWD: ALL" | sudo tee /etc/sudoers.d/healthtracker
   ```

5. **Link the keys.** On the Linux VM (Claude can run these):

   ```sh
   scripts/mac-vm/connect.sh key        # prints the Linux VM's public key
   scripts/mac-vm/connect.sh address    # prints the Linux VM's address
   scripts/mac-vm/connect.sh host utm-mac-1 2222 <guest user>
   ```

   On the guest, add that public key to `~/.ssh/authorized_keys`, then
   create the tunnel key and print it:

   ```sh
   ssh-keygen -t ed25519 -N '' -f ~/.ssh/healthtracker_tunnel
   cat ~/.ssh/healthtracker_tunnel.pub
   ```

   On the Linux VM, authorize it for that guest's port only:

   ```sh
   scripts/mac-vm/connect.sh authorize 2222 '<the guest public key>'
   ```

6. **Start the tunnel by hand** on the guest, once:

   ```sh
   ssh -N -i ~/.ssh/healthtracker_tunnel -R 2222:localhost:22 <linux user>@<linux VM address>
   ```

   Check from the Linux VM with `ssh utm-mac-1 sw_vers`.

7. **Provision.** Copy Xcode 27 (`Xcode.app` from your Mac, or the `.xip`)
   into the shared directory, then on the Linux VM:

   ```sh
   scripts/mac-vm/provision.sh utm-mac-1 --xcode "/Volumes/My Shared Files/Xcode.app"
   ```

   This runs `scripts/mac-vm/setup-guest.sh` on the guest. It installs
   Xcode, accepts the licence, runs Xcode's first launch, downloads the iOS
   and watchOS Simulator runtimes (watchOS for the watch app's screenshots;
   CI only builds the watch app), allows UI tests to run over SSH (Developer Tools
   security and automation mode), installs Homebrew, XcodeGen and rsync,
   stops the guest from sleeping, and installs a LaunchDaemon that keeps the
   tunnel up across reboots and network drops. Once it finishes, stop the
   tunnel you started in step 6 (Ctrl-C). The daemon takes over within 30
   seconds.

   It's safe to run again, for example to update Xcode.

For the second guest, repeat with `utm-mac-2` and port `2223`. `run.sh`
picks it up from `~/.ssh/config` without further changes.

Status: `utm-mac-1` and `utm-mac-2` are set up. Both come back on their own
after a reboot: automatic login, then the tunnel daemon reconnects within
about 30 seconds.

After a Sandbar reset of the Linux VM, `~/.ssh` is gone. Re-run step 5's
Linux side (`key`, `host`, `authorize`) and add the new public key to each
guest. The guests' tunnel daemons reconnect on their own.

## Running jobs

From the checkout on the Linux VM:

```sh
scripts/mac-vm/run.sh packages      # swift test: HealthStore, HealthSync, LabelScanning, HealthIntents
scripts/mac-vm/run.sh packages HealthStore --filter BackupTests  # one package, with swift test arguments
scripts/mac-vm/run.sh build         # build for macOS and iPhone, and CI's warnings check; no tests
scripts/mac-vm/run.sh macos         # build, warnings check, gate tests on macOS
scripts/mac-vm/run.sh macos --evidence  # ... and every evidence test
scripts/mac-vm/run.sh ios           # the same on an iPhone simulator (also takes --evidence)
scripts/mac-vm/run.sh ios --changed # only the gate tests this branch's changes reach, as a PR run selects them (also macos)
scripts/mac-vm/run.sh ipad          # ... on an iPad simulator, CI's full iPad list
scripts/mac-vm/run.sh all           # packages, macos and ios, one after another
scripts/mac-vm/run.sh ios -only-testing:HealthTrackerUITests/TrendsTests
scripts/mac-vm/run.sh sh xcodebuild -version
```

With a package name, `packages` runs that package only and passes the rest
on to `swift test`. Use it for a targeted run, not `sh swift test …`: it
keeps the warnings flag, and it runs in the compile lane.

`packages` treats compiler warnings as errors (`-Xswiftc -warnings-as-errors`),
as CI's package steps do, so a warning fails it here before it fails CI. The
first run with the flag rebuilds the packages from scratch.

`build` runs `build-for-testing` for macOS and for the iPhone simulator, then
CI's `.github/scripts/check-build-warnings.sh` on each result bundle. It
fails on a compile error or any warning, naming the file and line, and runs
no tests: run it before pushing an app change. `macos`, `ios` and `ipad`
run the same build and check first, and stop there on a warning, as CI does.

The test presets choose tests as CI does (README "UI test selection"):
`macos` and `ios` run the gate tests, `--evidence` adds every evidence test
(`testEvidence…`), and `ipad` runs CI's full iPad list. Explicit
`-only-testing:` arguments replace that choice. Each test has CI's execution
time allowance (5 minutes, 10 at most), so a hung test fails as it does in CI.
`ios` runs all of the iPhone tests on the one VM, not in CI's two shards
(README "UI test shards"); to run one shard, pass its
`.github/scripts/ui-test-selection.sh --shard K/N ios` arguments.

`--changed` (on `macos` and `ios`, not `ipad`) selects as a PR run would. The
host lists the files changed since the merge base with `origin/main`, plus
uncommitted and untracked ones, and sends them to the guest as
`.changed-files`. The guest hands the list to
`.github/scripts/ui-test-selection.sh`, as CI's `changes` job does, and that
script decides what runs. With no merge base (fetch `origin/main`), `run.sh`
warns and runs without `--changed`. `scripts/mac-vm/run.sh
--print-changed` prints the list. A run with `-only-testing:` (from `--changed`
or by hand) that ran no test fails, as in CI.

#### Jobs side by side

A guest runs jobs in different lanes at the same time, so up to one `macos`,
one `ios` or `ipad`, and one compile job (`packages` or `build`) run together
on a guest. Two jobs for the same lane don't: the second waits on the other
guest, or until the lane frees up.

- The build step of `macos`, `ios` and `ipad` takes the compile lane while it
  builds, at lower priority (`nice 10`), and gives it back before the tests
  run. A UI job's build may therefore wait for another compile job on that
  guest. It waits (and says so) rather than failing, within the same deadline.
- `sh` and `all` take the whole guest. They close it to new jobs while they
  wait for the running ones to end, then hold every lane.
- A worktree runs one job per guest at a time. Another job for the same
  worktree goes to the other guest, or waits.

Measured on `utm-mac-2` in December 2026, with `SmokeTests` and
`QuickLoggingTests` (6 tests), three runs each. "Side by side" ran the macOS
and iPhone runs together, with a `build` from a third worktree:

| Tests | Alone | Side by side |
| --- | --- | --- |
| macOS | 188, 207, 259 s, all passed | 228, 227, 231 s, all passed |
| iPhone | 228, 223, 230 s, all passed | 230, 236, 238 s, all passed |

Swap use stayed about 0.6 GB. A `LoggingFlowTests` and `BarcodeTests` run
on macOS took about 500–530 s alone and 580–605 s beside an iPhone run. It
failed the same menu tests ("timed out while waiting for menu open
notification") either way, so those failures don't come from lanes.

Measured on `utm-mac-1` (6 cores, 16 GB) in December 2026:

| Preset | Time | Where it goes |
| --- | --- | --- |
| `packages` | about 40 s | Mostly compiling; the tests take about 2 s |
| `macos` | about 15 min (measured with 18 UI tests; there are now 43, gate and evidence) | Almost all UI tests; the build and unit tests take under 30 s |
| `ios` | about 13 min (measured with 15 UI tests; now 44) | Almost all UI tests |

So for a fast loop, run the package tests, and the UI tests a change reaches
with `--changed`. Leave the full UI suites to CI.

The flags match CI (`.github/workflows/ci.yml`). Result bundles stay on the
guest in `~/healthtracker-jobs/<worktree>/build/results/`, and the build's in
`build/build-<platform>.xcresult`.

### Cleanup

Before each job, once it holds its lane, `guest-run.sh` removes what the
guest would otherwise keep for ever, and prints what it removed and the free
space left. A cleanup error never fails the job.

Jobs in other lanes run beside it, so cleanup has its own lock
(`.lanes/cleanup.lock`). A job skips cleanup while another job's cleanup
runs. It never removes a checkout, or that checkout's DerivedData, while a
job or sync holds the checkout's lock.

- Checkouts in `~/healthtracker-jobs` not used for 3 days. `run.sh` marks a
  checkout (`.last-used`) when it syncs it, and the job marks it again.
- While the guest has under 25 GiB free, more checkouts, least recently used
  first. It never removes the running job's checkout, one whose lock is held,
  or one used in the last hour (a synced checkout may be waiting for a lane),
  and warns when the floor can't be reached without one.
- DerivedData whose project no longer exists (Xcode records each folder's
  project in its `info.plist`), so a removed checkout's goes with it.
- Unavailable simulators, and the data of shut-down simulators other than
  the two the presets use (iPhone 17 and iPad Pro 13-inch (M5)) once it
  passes 500 MB. In December 2026 the iPhone 18 Pro and iPad mini on
  `utm-mac-1` held 2–3 GB each. The two in use keep their data (5–10 GB),
  which saves a cold boot on the next job.

A removed checkout costs one cold build the next time it is synced.

Every checkout shares the guest's app data, which a CI runner never has: a
store written by one branch's newer schema made another branch's
app-hosted unit tests crash at launch ("Cannot use staged migration with an
unknown model version"). So before testing, `macos` removes the app's
container (`~/Library/Containers/ca.furrypaws.healthtracker.app.dev`), and `ios` and
`ipad` uninstall the app from the simulator, so each run starts empty, as on
CI.

| Exit status | Meaning |
| --- | --- |
| 0 | The job passed. |
| 75 | No guest was reachable or provisioned for lanes, no lane came free before `HEALTHTRACKER_MAC_WAIT` ran out (one deadline across all guests), or the connection dropped. Nothing is known about the change: push it and let CI test it. |
| Anything else | The job ran and failed. |

`HEALTHTRACKER_MAC_HOSTS` overrides the guests tried (default: every
`utm-mac-*` host in `~/.ssh/config`). `HEALTHTRACKER_MAC_WAIT` sets how long to wait for a
free lane on any guest, in seconds (default 1800).

## Troubleshooting

- **Guest unreachable:** on the guest, check
  `sudo launchctl print system/ca.furrypaws.healthtracker.tunnel` and
  `/tmp/healthtracker-tunnel.log`.
- **UI tests hang or fail to launch the app:** check that the guest is
  logged in to its desktop (automatic login) and awake.
- **macOS UI tests fail on one guest but pass on CI, with clicks on the
  toolbar doing nothing** (for example "filter still shows non-favourites"
  or "food-name not found" after New Food): a system alert is probably
  covering the top of the app window. The test log shows `Found 1
  interrupting element: Dialog ... from Application
  'com.apple.UserNotificationCenter'`. `guest-run.sh` closes such alerts
  and turns off crash report dialogs before each job, but an alert that
  appears during a job still fails it; run the job again. Don't run
  `osascript` or other commands that ask for privacy approval on a guest:
  the approval prompt is one of these alerts.
- **macOS UI tests fail at a menu click** ("timed out while waiting for menu
  open notification"): investigate it as a real failure. Early in December
  2026 this always failed several tests on both guests that passed on CI, but
  it hasn't been seen since the guests were restarted on 16 December (issue
  #297). A restart is the likely cure, not a proven one. If the same tests
  pass on CI, restart that guest (`ssh utm-mac-1 sudo shutdown -r now`) and
  run them again.
- **macOS UI tests fail "Not hittable" on one guest, even run alone** (for
  example on the Log's Meal Actions button): a screen recording permission
  dialog may be stuck on its screen. Check with
  `ssh utm-mac-2 pgrep -fl universalAccessAuthWarn`. If it's running, close
  it with `ssh utm-mac-2 pkill -x universalAccessAuthWarn`. In December
  2026 this cleared it on `utm-mac-2`: it didn't come back, and the failing
  tests then passed. No click on the guest is needed.
- **"has no working main display":** `run.sh` skips a guest for `macos`
  and `all` jobs when macOS in the guest has no active main display
  (`CGMainDisplayID()` is 0). It happens when the host Mac turns its
  displays off and on: UTM reconfigures every guest's display at that
  moment, and a guest sometimes comes back with its only screen above the
  origin, where XCTest finds every element "not hittable". Restart that
  guest (`ssh utm-mac-1 sudo shutdown -r now`). Keeping the host's display
  on while the guests run (for example `caffeinate -d` on the host)
  avoids it. Hiding UTM's windows is fine.
- **A stuck job holds a lane:** if the Linux side was killed mid-job, the
  guest's job may still be running. Find it from the lane's holder file. A
  holder line counts only while its lock is held:

  ```sh
  ssh utm-mac-1 'cat healthtracker-jobs/.lanes/*.holder'
  ssh utm-mac-1 'kill -- -PGID'    # PGID from the holder line
  ```

  `kill -- -PGID` ends that job's process group only (its `lockf`,
  `guest-run.sh` and `xcodebuild` processes), so the lane frees and jobs in
  other lanes keep running.
- **"is up but not provisioned (run provision.sh)":** the branch's `run.sh`
  is the old one, which doesn't know lanes, and the guest has been switched to
  lanes. Merge `main` into the branch. Don't run `provision.sh` from that
  branch: it fails at its last step and changes nothing.

### Switching a guest to lanes, and back

A guest is switched by running `provision.sh` for it from `main` (or a branch
with the lanes scripts). Its last step makes the old scripts' `.ready` marker
a folder, so a branch with the old scripts can't start a job on the guest.
It then waits until the jobs the old scripts already started have ended,
queued ones included (at least two minutes), and only then writes
`.lanes/ready`, so a lane job never runs beside an old one.

To go back, on the guest:

```sh
cd ~/healthtracker-jobs
rmdir .ready
date -u +%Y-%m-%dT%H:%M:%SZ > .ready
rm .lanes/ready
```
