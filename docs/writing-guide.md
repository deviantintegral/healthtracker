# Writing guide

Follow this guide when you write or review documentation for HealthTracker: the README, the pages in `docs/`, and `AGENTS.md`. Read it before you start a writing task, not after.

It is adapted from the [sandbar writing guide](https://github.com/Lullabot/sandbar/blob/main/docs/contributing/writing-guide.md) (Apache-2.0), changed to fit this project. Text the app shows or speaks has its own rules in [UI text rules](ui-text.md).

## The voice

HealthTracker's docs are plain and direct. They sound like the person who built the app telling a friend how it works and where it falls short.

There are two readers. One uses the app and wants to know how to do something, or why a number looks the way it does. The other works on the app, as a developer or as a coding agent, and is in the middle of a task. Both want the answer first.

### Rules

1. Lead with the answer or the action. Background comes after, if at all.
2. Say "you" and use the present tense. "HealthTracker saves a safety copy," not "a safety copy will be saved."
3. Recommend, and give the reason. When the reader has to choose, say which option you would pick and why. Reference pages stay neutral.
4. State limits plainly. Say what the app doesn't do and what hasn't been checked on a real device. Don't hedge.
5. Claim only what is true. Drop "simply," "just" and "easy." Check a claim against the code, not against another page.
6. Prefer literal to figurative. An agent or a non-native reader may take a metaphor at face value.
7. Use one term per thing. The app's own names come from the glossary in [UI text rules](ui-text.md): *Reference Foods*, *My Foods*, *Daily Goal*.
8. Explain why when a step or a limit is surprising. One sentence is enough.

### Before and after

| Before | After | Rule |
| --- | --- | --- |
| Export Backup… (File menu, ⇧⌘E on the Mac; Settings > Backup & Restore on iPhone and iPad) saves everything to one file, wherever the system save panel reaches. | To save everything to one file, choose *File* > *Export Backup…* (⇧⌘E) on the Mac, or *Settings* > *Backup & Restore* on iPhone and iPad. | 1 |
| The CloudKit path is not verified until someone runs this check. | Nobody has run this checklist yet, so sync between two devices is unverified. | 4 |
| Scanning makes adding foods easy. | Scan a barcode, or photograph the label, instead of typing the values in. | 5 |

## Page types

The docs follow [Diátaxis](https://diataxis.fr/start-here/). Decide which of its four types a page is before you write, and don't mix two on one page.

| Page type | What it is for | Voice |
| --- | --- | --- |
| How-to guide | Doing one thing in the app or the repository. Most pages in `docs/guide/` are these. | Imperative and plain. Recommend where there is a choice. |
| Reference | Facts to look up: the backup format, the data sources, the UI text glossary. | Neutral. Facts only. |
| Explanation | Why something works the way it does: how a number is calculated, what sync can and can't tell you. | Opinion and trade-offs belong here. |
| Tutorial | Learning by doing, start to finish. The setup pages are the closest we have. | Guiding. Keep explanation to one sentence and link out. |

A guide page may end with a short *How it works* section when the reader needs the explanation to trust a number. Keep it after the steps.

### Rules for every page

- The first paragraph says what the page is for.
- Use the same section names everywhere: *Before you start*, *How it works*, *Limits*, *Related*.
- How-to titles are imperative ("Back up and restore"), not "How to back up".
- Order content by what a reader does first, then what they do often, then what they do rarely.
- Keep the list of links at the end short. Five or fewer.

## Who each part is for

| Where | Reader | What belongs there |
| --- | --- | --- |
| `README.md` | Anyone arriving at the repository | What the app is, its state, and links. No detail that has a page. |
| `docs/guide/` | People who use the app | What the app does and how to do it. No type names, file paths or test flags. |
| `docs/` | People who work on the app | Setup, architecture, CI, checklists and reference. |
| `AGENTS.md` | Coding agents, and developers who want the rules in one place | The rules a change must follow, each with a pointer to the code that owns it. |

Keep an implementation detail on a guide page only when the reader needs it to make a decision or fix a problem.

## Style

- Canadian English, as in the app: "favourite", "colour", "licence" (noun), "millilitre".
- Put UI text in italics, written as the app shows it: *Settings* > *My Goals*, *Use This Goal*. Quote text the app displays as a message or a value: "Last sync completed".
- Write keyboard shortcuts as symbols, after the command: *File* > *Export Backup…* (⇧⌘E).
- Say *iPhone*, *iPad*, *Mac* and *Apple Watch* for the devices, and *Apple Health* for the service.
- Use sentence case for headings and list items.
- Use the active voice. Be specific. Cut filler.
- Define an acronym or internal term at first use, or link to the page that does.
- Vary sentence length, and break up long paragraphs with lists or headings. A bullet that runs past three sentences wants its own heading.
- Write link text that says where the link goes.
- When something is untested, say so with the word **unverified**, and link the issue that tracks it if there is one.
- Remove history. Describe how things are, not how they came to be. The changelog and the Git history record what changed.

## Review checklist

Ask these questions of any docs change.

- Is the page one type, or is it mixing two?
- Does the first sentence give the answer or the action?
- Can every sentence be taken literally?
- Is each claim true in the code today?
- Where the reader has to choose, is there a recommendation with a reason?
- Does a user page name a type, a file or a test flag it doesn't need?
- Would any line annoy on the tenth read? Cut it.

## Before you open a pull request

- Don't hard-wrap Markdown. Put each paragraph or list item on one line, so a reworded sentence changes one line in the diff.
- Check that every relative link and anchor resolves.
- When a change adds or renames a page, update the index in [docs/README.md](README.md).
- Docs-only changes skip the Apple CI jobs, so a docs pull request is quick to check. See [Continuous integration](ci.md).
