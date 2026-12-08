---
id: 6
group: "scan-food-docs"
dependencies: []
status: "completed"
created: 2026-12-08
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Document Scan Food

## Objective
Update README, CLAUDE.md and (if needed) `docs/ui-text.md` for one barcode-first Scan Food.

## Skills Required
Technical writing in the repo's voice (short plain sentences, the spelling README uses).

## Acceptance Criteria
- [ ] README "Label scanning" and "Barcodes": one Scan Food (Foods toolbar, Add Food, File > Scan Food… ⇧⌘O), barcode first: own food opens; bundled product Save / Check Label; unknown barcode or Skip → front and panel photos; from Foods read in the background (To Review), from Add Food read right away then the amount (no Read Later there); a barcode found in skipped photos is kept on the new food (front's wins), and if one of your foods already has it, Possible Duplicate lists that food first and a new food is saved without it; a bundled-only barcode is just kept. Dropped/pasted/imported photos are checked for a barcode first.
- [ ] No README text mentions separate Scan Label or Scan Barcode buttons, File > New Food from Photos…, File > New Food from Barcode Photo… / Scan Barcode…, or ⌥⌘O (check the keyboard shortcut lists too).
- [ ] CLAUDE.md: the plan 57 rule names Scan Food (Foods queues through `PendingScan.queue`/`PendingScanRunner`; only Add Food reads in the sheet); the duplicate-matching rule says `DuplicateMatcher` also matches by barcode and a new food from a scan never takes a barcode another food has; any shortcut-exception text naming the old commands is updated.
- [ ] `grep -n -E 'Scan Label|Scan Barcode|New Food from Photos|Barcode Photo|⌥⌘O' README.md CLAUDE.md docs/*.md` shows only intended mentions (e.g. history in plan files is fine; docs aren't).

## Technical Requirements
`README.md`, `CLAUDE.md`, `docs/ui-text.md` only if it names the old buttons. No code.

## Input Dependencies
None (behaviour defined in plan 58).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Read plan 58 in full (`.ai/strikethroo/plans/58--scan-food-barcode-first/plan-58--scan-food-barcode-first.md`). Keep edits minimal; match existing style. No test needed (docs only). Other agents edit Swift files in parallel; don't touch them.
</details>
