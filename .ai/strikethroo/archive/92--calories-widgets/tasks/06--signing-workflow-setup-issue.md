---
id: 6
group: "signing"
dependencies: [2]
status: "completed"
created: 2026-12-29
skills:
  - github-actions
  - python
complexity_score: 5
execution_profile: "demanding"
---
# TestFlight: sign the extension, name what is missing, open the setup issue

## Objective
Make `testflight.yml` sign the extension and name any missing setup, and give the owner the steps.

## Skills Required
github-actions, python

## Acceptance Criteria
- [x] The secrets check lists `PROFILE_IOS_WIDGETS` and `PROFILE_MAC_WIDGETS`.
- [x] A script checks each decoded profile's bundle ID, App Group and, for the iOS widget, Data Protection, reports every problem at once, and has fixture tests that run on Linux.
- [x] Archive, export and the exported-app check cover the extension on both platforms; `actionlint` passes.
- [x] `docs/testflight.md` lists the steps, and one open issue labelled `manual testing` holds the same steps and the on-device checks.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`.github/workflows/testflight.yml`, `.github/scripts/`, `docs/testflight.md`, `gh issue create`.

## Input Dependencies
Task 2's bundle IDs, App Group and settings.

## Output Artifacts
The setup issue's number for the pull request.

## Implementation Notes
<details>
Read the group ID from the xcconfig rather than repeating it. Write a few tests, mostly integration. Test custom logic, critical paths, edge cases, error conditions and integration points. Don't test framework or library behaviour, trivial accessors or static configuration. Combine related scenarios in one test.
</details>
