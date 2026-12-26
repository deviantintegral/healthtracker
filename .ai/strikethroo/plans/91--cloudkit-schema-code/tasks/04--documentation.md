---
id: 4
group: "documentation"
dependencies: [2, 3]
status: "completed"
created: 2026-12-26
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Documentation

## Objective
Describe the new flow, the one-time setup and the yearly renewal, so the user can finish the setup from the docs alone.

## Skills Required
Technical writing, following `docs/writing-guide.md`.

## Acceptance Criteria
- [x] `docs/testflight.md`, `docs/icloud-sync.md`, `docs/ci.md`, `docs/development.md` and `AGENTS.md` are updated as the plan's "Documentation" section lists.
- [x] Every command, file name, secret name and exit status in the text matches the code (checked by reading the workflows and the tool, not the task files).
- [x] What hasn't run yet (the token, the import, the comparison with a real export) is marked **unverified**.
- [x] Every relative link and anchor in the changed files resolves, checked with a script.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Canadian English. One line per paragraph or list item. No history in the text.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
The updated pages.

## Implementation Notes
<details>

Read `docs/writing-guide.md` first, then the plan and the finished code.

- `docs/testflight.md`: other pages link to the anchor `#9-deploy-the-cloudkit-schema-to-production`; keep that heading. Rewrite step 9 around: the issue arrives, press *Deploy Schema Changes* in CloudKit Console, re-run. Add the one-time setup: create a management token in CloudKit Console (settings for the account's tokens), create the `cloudkit-schema` environment with `main` as the only deployment branch and **no** required reviewer, and add `CLOUDKIT_MANAGEMENT_TOKEN` and `APPLE_TEAM_ID` as its secrets. Then the one-time proof: run the Debug build with `-initialize-cloudkit-schema` as today, export Development with the workflow, and compare it with the committed file using `CloudKitSchemaTool compare` in both directions; the import switch stays off until that passes. Keep the "a field's encryption can't change" warning and the reset steps where they are still needed. Add the yearly token renewal under *Renewing and revoking*. The upload section says the gate runs before the approval.
- `docs/icloud-sync.md`: "Create and deploy the CloudKit schema" names the file, the command and the workflow; importing the file may remove a feature branch's fields from Development, and that branch's next Debug run puts them back. Checklist step 13 points to the Linux check.
- `docs/ci.md`: the `linux` job's new step, the workflow under *Other workflows*, and the skipped workflows list.
- `docs/development.md`: the generator's command on a Mac and the pipeline from Linux.
- `AGENTS.md`: *Schema and storage* (every schema change regenerates the file; the test that fails), *iCloud* (CI imports into Development only, nothing imports into Production, the relationship list in the encryption check), the `-initialize-cloudkit-schema` exception (what it is now for), *TestFlight*, and *Commands*.
</details>
