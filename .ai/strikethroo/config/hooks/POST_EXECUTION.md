# POST_EXECUTION Hook

## Validation Gates

Before marking the blueprint as complete, verify:

- [ ] All linting rules must pass without errors. If no linter is configured, skip this step
- [ ] All tests must pass successfully. If no test suite is configured, skip this step
- [ ] Verify all tasks in the plan have `status: "completed"` in their frontmatter
- [ ] Verify that the AGENTS.md documentation or related documents are still correct after this plan execution
- [ ] Execute the **Self Validation** steps defined in the plan document. These are concrete verification procedures (e.g., Playwright browser checks, database CLI queries, screenshots) that confirm the implementation works in the real system. If any step fails, treat it as a validation gate failure

## Pull Request UI Evidence

If the plan changed anything visible in the UI, the plan is not complete until its pull request description shows that work:

1. **Capture**: CI exports the XCUITest screenshot and screen-recording attachments from the `.xcresult` bundles (`xcrun xcresulttool export attachments`) and uploads them as the `ui-media` artifact. Download it with `gh run download <run-id> -n ui-media`.
2. **Embed**: write the PR description with a "Screenshots" section that references the files by relative path, one image per screen and platform: `![<screen> (<platform>)](./<file>.png)`. Reference videos the same way (`![<flow>](./<file>.mp4)`); GitHub renders them as players.
3. **Upload**: from the directory holding the description and the media, run `gh pr edit <n> --body-file body.md --attach ./<file>.png --attach ./<file>.mp4 …` (up to 50 files per command). `gh` uploads each file as a GitHub attachment and rewrites the `./<file>` references to `https://github.com/user-attachments/assets/…` URLs. Don't commit media to the repository or to a media branch.
4. **Verify**: read the description back with `gh pr view <n> --json body`, confirm no `./` references are left, fetch each attachment URL and confirm HTTP 200 (an upload can silently 404: put its `./<file>` reference back and attach it again), and look at each image to confirm it shows the expected screen. A broken image or a screenshot of the wrong screen is a validation gate failure.

If evidence can't be produced (for example the UI test can't drive the app on the runner), say so explicitly in the PR description, with the reason. Never imply the UI was seen when it wasn't.

## Cleanup
Assess whether the current plan has left tech debt behind or if it has created dead code. None of those are acceptable. Fix them and leave behind the most maintainable code change possible.

Backwards compatibility and legacy support are only tolerated if explicitly expressed by the user. Unless it is called out in the plan, you are to assume that backwards compatibility layers are tech debt that should be eliminated.

## Failure Behavior

If any validation gate fails:

- **Document the failure** in the plan file with details about which gate failed
- **Provide actionable next steps** for resolving the failure in a new task for the plan, following `<root>/config/templates/TASK_TEMPLATE.md`
- **Execute the task** using the `st-execute-task` skill
