# Releases

A release is cut by merging a pull request that release-please keeps open. This page covers how versions and release notes are made, how to reword a note, and how a release reaches TestFlight.

## How a release is made

1. Every pull request is squash-merged with a [Conventional Commits](https://www.conventionalcommits.org/) title, such as `feat(log): add meal editing`.
2. On each push to `main`, `release-please.yml` updates a release pull request, titled `chore(main): release healthtracker …`, with the next version and its `CHANGELOG.md` entry.
3. Merging that pull request tags a GitHub release, and starts a TestFlight upload that waits for approval. See [TestFlight](testflight.md).

A release pull request changes only `CHANGELOG.md`, `.release-please-manifest.json` and `MARKETING_VERSION` in `project.yml`. It is made with the default `GITHUB_TOKEN`, so it gets no CI run. It is the one kind of pull request to merge with `gh pr merge --admin`.

## Release notes are the app's What's New

`CHANGELOG.md` is bundled into the app, and the What's New sheet reads it. There is nothing else to maintain, and the app makes no network request for it.

That makes a pull request title user-facing text. Word a `feat`, `fix` or `perf` title for the people using the app. These examples are made up to show the difference, and aren't from the changelog:

| Instead of | Write |
| --- | --- |
| `fix(scanning): guard nil barcode in PendingScanRunner` | `fix(scanning): keep a scan when its barcode can't be read` |
| `feat(watch): add WatchQuickCaloriesEntry` | `feat(watch): log calories without choosing a food` |

HealthCore's `Changelog` reads the file. It drops the links, shows the scope as the part of the app, and hides entries whose scope people don't see. The hidden scopes are in `Changelog.hiddenScopes`: `build`, `ci`, `config`, `deps`, `dev`, `docs`, `mac-vm`, `release`, `test`, `tests` and `ui-tests`. Give work that people can't see one of those scopes, and add a new such scope to the list.

Keep every title to 64 characters or fewer, type and scope included. GitHub cuts a subject at 72 characters, and squash-merging appends ` (#NNN)`. Count before you create or rename a pull request:

```sh
printf '%s' "$TITLE" | wc -m
```

## Reword a note after its pull request merged

Edit that pull request's description to add release-please's override. release-please reads it the next time it updates the release pull request.

```
BEGIN_COMMIT_OVERRIDE
feat(watch): log calories without choosing a food
END_COMMIT_OVERRIDE
```

## Version and build numbers

- The **version** comes from release-please, which writes it to `MARKETING_VERSION` in `project.yml`.
- A TestFlight upload's **build number** is the UTC time of the upload, as `YYYYMMDDHHMM`.
- A Debug build shows the commit hash instead: `0.1.0 (abc1234)`, with `-dirty` for uncommitted changes. The Mac VMs and CI pass it as `HEALTHTRACKER_GIT_COMMIT`.

## Related

- [TestFlight](testflight.md)
- [Continuous integration](ci.md)
- [Welcome, tips and What's New](guide/welcome.md#whats-new)
