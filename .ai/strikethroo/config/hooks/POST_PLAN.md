# POST_PLAN Hook

Ensure the plan includes a _Self Validation_ section describing the steps the LLM will take to validate that the plan was completed successfully.

Also, answer the question _Does this plan need to update the documentation, or the AGENTS.md_.

## UI Evidence

If the plan changes anything visible in the app's UI (screens, menus, settings, sheets, flows), its _Self Validation_ and _Success Criteria_ must include:

- Capturing **screenshots** of every new or changed screen, on both iOS (Simulator) and macOS where the feature exists on both. Use XCUITest attachments, so CI produces them.
- Capturing a **video** (screen recording) of any multi-step flow where a still image would not show that it works.
- Embedding them in the plan's pull request description, following the "Pull Request UI Evidence" section of `POST_EXECUTION.md`.
- Meeting the **Demo Readiness** checklist in `POST_EXECUTION.md` for every new or changed screen. The plan names the states each screen needs (empty, error, permission denied and so on) and the realistic sample data its UI tests use for screenshots.
