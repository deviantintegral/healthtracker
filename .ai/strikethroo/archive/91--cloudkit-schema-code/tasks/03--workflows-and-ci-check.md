---
id: 3
group: "workflows"
dependencies: [1]
status: "completed"
created: 2026-12-26
skills:
  - github-actions
  - bash
complexity_score: 6
complexity_notes: "One workflow with two callers. Splitting the gate from the workflow it calls would only add a hop."
execution_profile: "demanding"
---
# Schema workflow, TestFlight gate and the Linux check

## Objective
Import the committed schema into Development on merge, tell the user when Production is behind, stop a TestFlight upload when Production is behind or can't be checked, and check encryption in CI's Linux job.

## Skills Required
GitHub Actions (environments, reusable workflows, permissions) and bash.

## Acceptance Criteria
- [x] `.github/workflows/cloudkit-schema.yml` runs on a push to `main` that changes `Packages/HealthStore/CloudKitSchema.ckdb`, by hand, and by `workflow_call`. No trigger is a pull request.
- [x] It names each missing secret, imports into Development only (a fixed value, never an input) and only while the import switch is on, exports Production, compares, and opens, updates or closes one issue.
- [x] By hand it can instead export one environment's schema as an artifact and stop.
- [x] `testflight.yml` has a gate job that calls it and that the upload job `needs`, for the manual start and the release call. Nothing is signed or archived when it fails.
- [x] Any failure to export or compare, other than "missing" and "different", fails as "can't check" and says how to renew the token.
- [x] CI's `linux` job runs `CloudKitSchemaTool check` on the committed file.
- [x] `actionlint` passes on every workflow (with shellcheck if installed), and the issue and status logic has been run locally against a stub `gh` for: missing, different, up to date with and without an open issue.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
The `xcode-27` runner, `xcrun cktool`, `gh`. Pinned actions as the other workflows pin them. No third-party action.

## Input Dependencies
Task 1's tool. Task 2 creates the schema file in parallel; use its path as given.

## Output Artifacts
The workflows task 4 documents.

## Implementation Notes
<details>

Read the plan's "The schema workflow" and "The TestFlight gate", `testflight.yml`, `release-please.yml`, and the `report` job in `ci.yml`, whose issue handling you should match.

Facts checked on the Mac VM (Xcode 27.2, cktool 1.0.23001):
- `xcrun cktool export-schema --team-id T --container-id C --environment production --output-file F`; `import-schema … --environment development --validate --file F`.
- cktool reads the management token from the environment variable `CLOUDKIT_MANAGEMENT_TOKEN`. Use that and never `--token`, so it isn't on a command line. A bad token exits 1 with "Session has expired or is invalid. A new management token may be required."

**Workflow.**
- Job on `xcode-27`, `environment: cloudkit-schema`, secrets `CLOUDKIT_MANAGEMENT_TOKEN` and `APPLE_TEAM_ID` of that environment. The container is `iCloud.ca.furrypaws.healthtracker`. A timeout of about 20 minutes. Don't use `setup-xcode` (it installs XcodeGen and deletes simulators, which this doesn't need); select Xcode 27.2 with the same `xcode-select` line.
- Guard: fail unless `github.ref` is `refs/heads/main`, as `testflight.yml` does, so a wrongly configured environment isn't the only protection.
- `workflow_call` input `sha` (required); check out that commit, else `github.sha`. In a called workflow `github.event_name` is the caller's, so recognise a call by `inputs.sha`. A call never imports: it only exports Production and compares.
- `workflow_dispatch` input `export` (choice `no`, `development`, `production`; default `no`): when not `no`, export that environment, upload it as the artifact `cloudkit-schema-<environment>` and do nothing else.
- Import switch: a workflow-level `env: IMPORT_ENABLED: 'false'` with a comment that it is turned on, and removed, once the generator's file has been compared with a real export of Development (plan 91). When off, the step is replaced by a notice saying so.
- Build the tool with `swift build -c release --product CloudKitSchemaTool` in `Packages/HealthCore` before the network steps, so a build failure isn't mistaken for a failed check. Run the encryption `check` before importing.
- Compare statuses: 0 up to date; 3 missing; 4 different; anything else can't check. On a push or a manual run, 3 opens the issue and the run passes (the deploy is the user's step), 4 opens the issue and fails. In a call, 3 and 4 both fail, after the issue is updated, with an `::error::` that gives the list and the Console link.
- Issue: title "CloudKit Production schema is behind", found as `ci.yml` does. The body has the tool's `--report` Markdown, the link `https://icloud.developer.apple.com/` with the container name, *Deploy Schema Changes*, how to re-check (`gh workflow run cloudkit-schema.yml --ref main`), and the run's link. When it is open, edit the body and comment only if the lists changed, so a phone isn't notified for nothing. When Production is up to date, comment and close it. For status 4, say that a deploy can't fix it and link `docs/icloud-sync.md`. A failure to write the issue must not make the gate pass, and must not hide the real result.
- Put the logic that would otherwise be inlined twice in `.github/scripts/cloudkit-schema-issue.sh`, so it can be run locally with a stub `gh`.
- Permissions: `contents: read`, `issues: write` on the job. A called workflow can't get more than its caller gives, so the gate job in `testflight.yml` and the `testflight` job in `release-please.yml` need `issues: write` too, and the gate job needs `secrets: inherit`, for the reason `release-please.yml`'s comment gives. Keep the upload job at `contents: read`. That comment also says the repository has no secrets outside `testflight`: correct it.
- Concurrency: one group for push and manual runs, never cancelled. GitHub drops an older *waiting* run in a group, so a call must not share it: give calls a group of their own per `github.run_id`.
- Never put `inputs.*` or secrets straight into a `run:` script; pass them through `env:`.

**ci.yml.** Add a step to `linux` after "Test HealthCore": `swift run -Xswiftc -warnings-as-errors CloudKitSchemaTool check ../HealthStore/CloudKitSchema.ckdb` (same flags, so nothing is rebuilt). Add `cloudkit-schema` to the workflows in the `skip` pattern of the `changes` job, beside `testflight`, and to the comment above it.
</details>
