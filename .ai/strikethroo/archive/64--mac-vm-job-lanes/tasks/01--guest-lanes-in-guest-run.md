---
id: 1
group: "guest-lanes"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - bash-scripting
  - macos-xcode-tooling
complexity_score: 7
complexity_notes: "One file and one protocol, but many lock edge cases (gate, nested locks, deadline, cleanup beside jobs). Splitting would put two agents in the same file around one lock design, so it stays whole; the protocol below removes the design ambiguity."
execution_profile: "demanding"
---
# Lanes, checkout lock and cleanup in guest-run.sh

## Objective
Replace the single per-guest `lockf` lock in `scripts/mac-vm/guest-run.sh` with three lanes (macOS UI, simulator, compile), a whole-VM gate, a per-checkout lock and holder files, make cleanup safe beside other jobs, run build steps at lower priority, clear system alerts only in macOS UI and whole-VM jobs, and let `packages` run one package with `swift test` arguments.

## Skills Required
bash-scripting (bash 3.2, `lockf`), macos-xcode-tooling (xcodebuild, simctl, how jobs share the guest).

## Acceptance Criteria
- [x] Implements the **Lane protocol** below exactly (paths, lock order, exit statuses, holder line).
- [x] Lane names are constants in one place near the top; making two lanes exclusive of each other is a one-line change (documented in a comment).
- [x] Every build step (`xcodegen` + `build_for_testing` in build/macos/ios/ipad, and `swift test` in packages) runs under `nice -n 10`. UI jobs hold the compile lane only for the build step and release it before testing.
- [x] `clear_system_alerts`' `pkill UserNotificationCenter` loop runs only for `macos`, `sh` and `all`; `defaults write com.apple.CrashReporter DialogType -string none` stays in every job.
- [x] Cleanup takes `.lanes/cleanup.lock` with `-t 0` (skips with a message if held), removes a checkout only while holding that checkout's lock with `-t 0` (`lockf -k -t 0 .lanes/checkouts/NAME.lock rm -rf DIR`), keeps the existing 3-day / 25 GiB / last-hour / own-checkout rules, and its checkout count ignores dot-folders.
- [x] `packages` with no args runs the four packages as now; `packages PKG [ARGS...]` runs `swift test --package-path Packages/PKG -Xswiftc -warnings-as-errors ARGS...` only; an unknown PKG prints usage and exits 2 before any lock is taken.
- [x] Header comment (usage text) describes the lanes, the `packages` form and neutral `--changed` wording ("selects as a PR run would", no mention of "every gate test" fallback). The `sed -n 'A,Bp'` line ranges used for usage output still match the header.
- [x] `shellcheck scripts/mac-vm/guest-run.sh` and `bash -n` report nothing; no bash 4 features (no `declare -A`, `${x,,}`, `mapfile`, `|&`, `;&`, negative array indices).

## Technical Requirements
macOS `lockf(1)`: `lockf [-k] [-s] [-t seconds] file command [args]`, exits 75 (EX_TEMPFAIL) when the lock isn't obtained within the timeout. No shared mode, no queue. Guest bash is 3.2.

## Input Dependencies
None. Task 3 (run.sh) and task 2 (setup-guest.sh) implement the other side of the same protocol in parallel.

## Output Artifacts
Updated `scripts/mac-vm/guest-run.sh`.

## Implementation Notes
<details>

### Lane protocol (shared with tasks 2 and 3; do not change it without telling the coordinator)

Guest layout, all under `J=~/healthtracker-jobs`:
- `J/.lanes/` holds everything lane-related, outside every checkout. The glob `"$J"/*/` already skips dot-folders.
- `J/.lanes/ready`: the NEW provisioning marker (a file, written by setup-guest.sh; task 2). New run.sh uses only guests that have it.
- `J/.ready`: the OLD marker. setup-guest.sh turns it into a FOLDER (task 2). guest-run.sh never touches it.
- `J/.lanes/gate.lock`: whole-VM gate. A whole-VM job (`sh`, `all`) holds it from the moment it starts on the guest until it ends. Every lane job first checks it with `lockf -k -t 0 gate.lock true`; if that fails the gate is closed and the job is busy.
- `J/.lanes/macos.lock`, `J/.lanes/simulator.lock`, `J/.lanes/compile.lock`: the lanes.
- `J/.lanes/<lane>.holder`: one line written right after taking a lane: `worktree=NAME preset=PRESET pid=PID pgid=PGID started=YYYY-MM-DDTHH:MM:SSZ`. Valid only while the lock is held (never delete-race it; just overwrite).
- `J/.lanes/cleanup.lock`: cleanup's own lock.
- `J/.lanes/checkouts/NAME.lock`: per-checkout lock, NAME = the checkout's folder name in `J`. Held by the guest-side rsync during a sync (run.sh wraps rsync in lockf) and by the job for its whole run.
- All lockf calls use `-k`. `mkdir -p "$J/.lanes/checkouts"` before use.

Preset to lanes:
- `macos`: macOS lane; plus compile lane for its build step only.
- `ios`, `ipad`: simulator lane; plus compile lane for its build step only.
- `packages`, `build`: compile lane.
- `sh`, `all`: whole VM = gate, then macOS, simulator, compile.

Lock order everywhere: checkout, gate, macOS, simulator, compile. Never take an earlier lock while holding a later one.

Invocation (unchanged): `guest-run.sh --wait SECONDS PRESET ARGS...`. SECONDS is now run.sh's REMAINING time to its deadline.
- Lane jobs take the checkout lock and their lane with `-t 0`. If the checkout is held, the gate is closed or the lane is held: print `guest-run: busy: <lane or "checkout" or "gate"> (<holder line if any>)` to stderr and exit 75 at once, having run nothing (no cleanup, no alerts).
- A UI job waits for the compile lane for its build step up to the time left of SECONDS (measured from guest-run's start). On timeout: print `guest-run: the compile lane stayed busy; no test was run` and exit 75.
- Whole-VM jobs take the checkout lock with `-t 0` (busy: 75), then WAIT up to SECONDS for the gate, then each lane in order with the remaining time; timeout: 75. Print a line when it starts waiting (`guest-run: waiting for the running jobs on this guest to end`).
- 75 always means nothing ran. The job's own 75 is reported as 1 (as now).
- Usage errors (no preset, unknown preset, unknown package, `sh` with no command) exit 2 before any lock.

### Suggested structure (bash 3.2)

lockf runs a command while holding the lock, so nest by re-executing this script with an internal marker env var, as the current script does with `HEALTHTRACKER_GUEST_LOCKED`:

```
# Stage 1 (no env marker): parse --wait, validate preset/package (exit 2), compute lanes.
#   exec lockf -k -t 0 "$J/.lanes/checkouts/$name.lock" /bin/bash "$0" --stage gate ...
#   (lockf exiting 75 because the checkout is held: catch it -- use a wrapper rather than exec,
#    so you can print the busy message; e.g. run lockf without exec and check $? = 75 AND
#    that the inner stage didn't run, via a distinct inner status or a marker env var.)
```

A simple, robust way to tell "lockf couldn't get the lock" from "the inner command returned 75": the inner stages never return 75 (they map the job's own 75 to 1), and they return 75 only themselves for "busy"/"timeout" AFTER printing their own message. So the outer level, on 75, prints the busy message only if the inner didn't (use an env var like `HEALTHTRACKER_GUEST_STAGE` and have each stage print its own busy line before exiting 75; the outermost lockf failure is the only silent one, so print the checkout-busy line there).

Holder line: written inside the lane stage after the lock is taken. `pgid=$(ps -o pgid= -p $$ | tr -d ' ')`. Write it with `printf '%s\n' ... > "$J/.lanes/$lane.holder"`.

The build step for UI jobs: put the existing `generate` + `select_tests` + `build_for_testing` part behind a re-exec, e.g. `lockf -k -t "$remaining" "$J/.lanes/compile.lock" nice -n 10 /bin/bash "$0" --build-step macos "$@"`, or factor it as: in the lane stage, call a function `with_compile_lane CMD...` that runs `lockf -k -t "$remaining" compile.lock nice -n 10 /bin/bash "$0" --internal FUNCTION ARGS...` where `--internal FUNCTION` runs one of this script's functions. Write the compile holder inside that internal call. `select_tests` sets a shell variable (`selection`) that the test step needs: either run select_tests in the lane stage (it doesn't compile; it only runs the selection script) and only put generate + build_for_testing under the compile lane, which is simplest. `remaining` = SECONDS minus elapsed since guest-run started (`start=$(date +%s)` in stage 1, passed through env), floored at 0.

`build` and `packages` are already in the compile lane, so they just run under `nice -n 10`.

`all`: runs packages, macos, ios in sequence inside the whole-VM stage; it already holds the compile lane, so its build steps must NOT try to take the compile lane again (lockf isn't re-entrant across processes: it would deadlock on itself). Use an env var such as `HEALTHTRACKER_HOLDS_COMPILE=1` set in the whole-VM stage that makes `with_compile_lane` run the command directly (still under nice).

Cleanup changes (clean_up):
- Wrap the call: `lockf -k -t 0 "$J/.lanes/cleanup.lock" /bin/bash "$0" --internal clean_up` or equivalent; if it returns 75, print `guest-run: cleanup: another job's cleanup is running; skipped` and go on.
- `remove_checkout`: `lockf -k -t 0 "$J/.lanes/checkouts/$(basename "$1").lock" rm -rf "$1"`; if 75, print `guest-run: cleanup: keeping $1 (a job or sync is using it)` and don't count it as removed. In the free-space loop, a checkout that can't be removed because it's in use must be skipped on the next iteration (don't loop forever): keep a space-separated "skip" list.
- Update the comment block ("It runs under the lock, so never beside another job") to the new rules.
- The final count: `find "$jobs_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*'`.
- Remove the lock file of a removed checkout? Leave it (tiny); or remove `$J/.lanes/checkouts/NAME.lock` after a successful removal while still under... simplest: leave them.

Cleanup and alert clearing run after the job holds its lane(s) (inside the lane stage), as now.

`fresh_mac_app_data` comment: "It runs under the lock" becomes "under the macOS UI lane". Simulator shutdown/uninstall comment: under the simulator lane.

`packages` arguments: 
```
packages() {
  if [ $# -gt 0 ]; then
    package="$1"; shift
    nice -n 10 swift test --package-path "Packages/$package" -Xswiftc -warnings-as-errors "$@"
    return
  fi
  ... the four, each under nice
}
```
Validate the package name (HealthStore|HealthSync|LabelScanning|HealthIntents) in stage 1, before locks, printing `guest-run: unknown package NAME (HealthStore, HealthSync, LabelScanning or HealthIntents)` and exit 2.

`--changed` wording: replace any "every gate test" text in comments/messages with wording that defers to ui-test-selection.sh ("selects as a PR run would"; "an empty list goes to the selection script as is").

Don't touch `.github/` or test code. Don't change how the selection script is called.

### Local verification (Linux has no lockf; use these)
- `shellcheck scripts/mac-vm/guest-run.sh && bash -n scripts/mac-vm/guest-run.sh` (expect no output).
- `grep -nE 'declare -A|mapfile|readarray|\$\{[a-z_]+,,|\|&' scripts/mac-vm/guest-run.sh` (expect nothing).
- If `utm-mac-1` or `utm-mac-2` is reachable (`ssh -o BatchMode=yes -o ConnectTimeout=5 utm-mac-1 true`), you may copy the script to a scratch folder on the guest (`~/healthtracker-jobs-scratch-lanes-test/`, NOT `~/healthtracker-jobs`) with `J` overridable by an env var such as `HEALTHTRACKER_JOBS_DIR`, and exercise the lock logic with `sh sleep` style presets against that scratch J only. Never take or remove locks in the real `~/healthtracker-jobs`, never run `provision.sh`, never kill processes you didn't start. Other agents are using the real guests. Clean the scratch folder up afterwards. If you add `HEALTHTRACKER_JOBS_DIR`, keep the default `$HOME/healthtracker-jobs`.

Commit nothing; the coordinator commits. Report a short summary of the structure, and anything in the protocol you found unworkable.
</details>
