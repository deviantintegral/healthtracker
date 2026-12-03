---
id: 5
group: "docs"
dependencies: [3, 4]
status: "pending"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Write .gitignore, README.md and CLAUDE.md

## Objective
Keep generated and build artifacts out of git, and document the Linux / CI / Mac development split for humans (README) and agents (CLAUDE.md).

## Skills Required
technical-writing.

## Acceptance Criteria
- [ ] `git check-ignore -v HealthTracker.xcodeproj Packages/HealthCore/.build DerivedData .DS_Store` reports all four as ignored.
- [ ] `git check-ignore -q project.yml .ai/strikethroo .claude` exits 1 (these are NOT ignored).
- [ ] README.md has sections covering: what runs where (Linux VM / GitHub Actions / Mac), Linux setup (swiftly, `swift test` in Packages/HealthCore), Mac setup (Xcode 27, `brew install xcodegen`, `xcodegen generate`, open the project, run on simulator; installing on a personal device with a free Apple ID "Personal Team"), CI overview, and repo layout.
- [ ] CLAUDE.md lists the agent conventions from the plan (logic in HealthCore with no Apple-only imports; edit project.yml and never commit .xcodeproj; run `swift test` before pushing; app/UI code is only verifiable on CI or the Mac; deployment targets iOS/macOS 27; bundle ID ca.furrypaws.healthtracker; no paid developer account so no signing in CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- `.gitignore` entries: `*.xcodeproj/`, `*.xcworkspace/` (generated), `.build/`, `.swiftpm/`, `DerivedData/`, `xcuserdata/`, `*.xcuserstate`, `.DS_Store`, `Packages/*/Package.resolved` is fine to keep committed, so don't ignore it.
- Keep README short (about one screen per section). Plain, direct prose. No marketing language.
- Reference the actual names from tasks 3 and 4 (scheme `HealthTracker`, workflow `ci.yml`, runner label and Xcode version from task 04's Outcome).

## Input Dependencies
Task 3 (project layout, names), task 4 (CI details and its Outcome section).

## Output Artifacts
`.gitignore`, `README.md`, `CLAUDE.md` at the repo root.

## Implementation Notes
<details>
1. Read tasks 03 and 04 (including Outcome sections) and the files they created to get exact names and versions.
2. Write `.gitignore` and run both check-ignore acceptance commands. The paths don't need to exist for `git check-ignore`.
3. Write README.md with sections: Overview, Where things run, Linux setup, Mac setup, CI, Layout. Mention that CI's macOS job hasn't run yet until the GitHub repo exists. Mention the free macOS runner minutes depend on the repo being public.
4. Write CLAUDE.md as a concise bullet list of conventions plus the key commands (`swift test`, `xcodegen generate`, the two xcodebuild commands from ci.yml).
</details>
