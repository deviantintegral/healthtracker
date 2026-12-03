---
id: 1
group: "toolchain"
dependencies: []
status: "completed"
created: 2026-12-03
skills:
  - linux-system-administration
  - swift-toolchain
complexity_score: 4
execution_profile: "standard-implementation"
---
# Install the Swift toolchain on the Linux VM

## Objective
Make `swift build` and `swift test` work on this Debian 13 (trixie) x86_64 VM so the HealthCore package can be built and tested locally.

## Skills Required
linux-system-administration (apt, sudo, PATH), swift-toolchain (swiftly / Swift.org toolchains).

## Acceptance Criteria
- [x] `swift --version` prints a stable Swift release (6.x or newer) in a fresh login shell (`bash -lc 'swift --version'`).
- [x] A throwaway package compiles and its tests pass: in a temp dir under the session scratchpad, `swift package init --type library --name Smoke && swift test` exits 0.
- [x] Note which tool and version were installed, and any fallback used, in this task file's Implementation Notes (append an "Outcome" line).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Prefer `swiftly`, the official Swift.org toolchain manager (https://www.swift.org/install/linux/). Install it for user `andrew` so `swift` is on PATH for login shells.
- Install whatever system dependencies swiftly reports (it prints an `apt-get install` line). Use passwordless `sudo` (authorized in this VM).
- This is a VM-only change. Commit nothing to the repo for this task.

## Input Dependencies
None.

## Output Artifacts
A working `swift` on PATH for later tasks (HealthCore tests, validation).

## Implementation Notes
<details>
1. Follow the current instructions at https://www.swift.org/install/linux/ for swiftly. Typically: download `swiftly-$(uname -m).tar.gz` from `https://download.swift.org/swiftly/linux/`, extract it, run `./swiftly init --quiet-shell-followup -y`, then source the env file it names (e.g. `~/.local/share/swiftly/env.sh`). Make sure the line it adds to `~/.profile`/`~/.bashrc` exists so new shells get `swift`.
2. Debian 13 may not be a supported swiftly platform. If `swiftly init` refuses or picks nothing, pass the closest platform explicitly (try `--platform debian12`, then `ubuntu2404`) and confirm the binary runs. If no native toolchain runs, stop, set status `failed` and describe what you saw. Don't build from source.
3. Run the apt-get line swiftly prints with `sudo`.
4. Verify with the acceptance commands. Run the smoke package in the scratchpad, never in the repo.
5. Append "Outcome: <tool>, <swift version>, <platform flag if any>" at the end of this file.
</details>

Outcome: swiftly 1.2.0, Swift 6.4.3 (swift-6.4.3-RELEASE), no platform flag (swiftly detected debian13 natively). `swiftly init` did not create the proxy links in ~/.local/share/swiftly/bin; running `swiftly link` fixed it.
