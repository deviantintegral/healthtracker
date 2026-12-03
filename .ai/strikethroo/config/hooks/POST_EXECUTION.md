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
2. **Publish**: commit the files to the orphan branch `pr-media` under `pr-<PR number>/`. Create the branch with `git switch --orphan pr-media` if it doesn't exist. Use a separate worktree so the plan's branch is untouched. Push it. The CI workflow ignores this branch.
3. **Embed**: in the PR description, add a "Screenshots" section with one image per screen and platform, using `![<screen> (<platform>)](https://raw.githubusercontent.com/deviantintegral/healthtracker/pr-media/pr-<n>/<file>.png)`. Link videos as `[<flow> (video)](https://raw.githubusercontent.com/.../<file>.mp4)` (GitHub does not inline raw-URL videos). Update the description with `gh pr edit <n> --body-file <file>`.
4. **Verify**: fetch each URL and confirm HTTP 200, and look at each image to confirm it shows the expected screen. A broken image or a screenshot of the wrong screen is a validation gate failure.

If evidence can't be produced (for example the UI test can't drive the app on the runner), say so explicitly in the PR description, with the reason. Never imply the UI was seen when it wasn't.

## Cleanup
Assess whether the current plan has left tech debt behind or if it has created dead code. None of those are acceptable. Fix them and leave behind the most maintainable code change possible.

Backwards compatibility and legacy support are only tolerated if explicitly expressed by the user. Unless it is called out in the plan, you are to assume that backwards compatibility layers are tech debt that should be eliminated.

## Failure Behavior

If any validation gate fails:

- **Document the failure** in the plan file with details about which gate failed
- **Provide actionable next steps** for resolving the failure in a new task for the plan, following `<root>/config/templates/TASK_TEMPLATE.md`
- **Execute the task** using the `st-execute-task` skill
