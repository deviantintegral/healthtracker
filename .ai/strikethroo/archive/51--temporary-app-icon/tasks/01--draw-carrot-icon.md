---
id: 1
group: "icon"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - vector-graphics
  - icon-composer
complexity_score: 4
execution_profile: "standard-implementation"
---
# Draw the carrot and build AppIcon.icon

## Objective
Create an original, simple flat carrot drawing as SVG layers and an Icon Composer `AppIcon.icon` bundle that uses them, plus a short origin and licence note, all under `HealthTracker/Resources/AppIcon/`.

## Skills Required
vector-graphics (hand-written SVG), icon-composer (the `.icon` bundle's `icon.json`).

## Acceptance Criteria
- [ ] `HealthTracker/Resources/AppIcon/AppIcon.icon/icon.json` exists, is valid JSON (`python3 -m json.tool` succeeds), has a plain light solid fill, one group with two layers (leaves, carrot body) that reference files in `AppIcon.icon/Assets/`, and supports square platforms (shared) and circles (watchOS).
- [ ] `AppIcon.icon/Assets/` holds two 1024 x 1024 SVGs (carrot body, leaves), each a few flat shapes, no text, no gradients, no external references (`grep -c 'href\|<text' ` prints 0).
- [ ] `HealthTracker/Resources/AppIcon/carrot.svg` is the composed preview (background, leaves and body) used to redraw or export the icon.
- [ ] `HealthTracker/Resources/AppIcon/README.md` says the drawing was made for this repository, is not derived from SF Symbols or any other icon, is temporary, and is under the project's licence (GPL-3.0-or-later with the App Store additional permission).
- [ ] A PNG render of `carrot.svg` (for example with `rsvg-convert` or Python, to `/tmp`) looks like a carrot at 1024 px and at 64 px. Not committed.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Original artwork only. Do not look at, copy or trace the SF Symbols carrot or any other app's or artist's icon; Apple's terms also forbid images confusingly similar to a symbol. Keep the design generic: a tapered orange root, slightly tilted, with two or three rounded green leaves, and optionally two or three short darker lines across the body.
- Fit within Apple's icon grid: keep the artwork inside roughly the central 70 percent of the 1024 canvas so the watch's circle mask and iOS rounded square don't clip it.
- No fonts, no bitmap images, no new dependencies.

## Input Dependencies
None.

## Output Artifacts
`HealthTracker/Resources/AppIcon/AppIcon.icon/` (icon.json and Assets/), `carrot.svg`, `README.md`. Task 2 wires them into `project.yml`.

## Implementation Notes
<details>
An Icon Composer `.icon` is a folder:

```
AppIcon.icon/
  icon.json
  Assets/
    leaves.svg
    carrot.svg
```

`icon.json` shape (layers listed top first):

```json
{
  "fill" : {
    "solid" : "srgb:0.99216,0.96471,0.92157,1.00000"
  },
  "groups" : [
    {
      "layers" : [
        { "image-name" : "carrot.svg", "name" : "carrot" },
        { "image-name" : "leaves.svg", "name" : "leaves" }
      ],
      "shadow" : { "kind" : "neutral", "opacity" : 0.5 },
      "translucency" : { "enabled" : true, "value" : 0.5 }
    }
  ],
  "supported-platforms" : {
    "circles" : [ "watchOS" ],
    "squares" : "shared"
  }
}
```

Each layer SVG uses `viewBox="0 0 1024 1024"` with `width="1024" height="1024"`, transparent background, only the shapes for that layer, positioned where they sit in the final icon. The preview `carrot.svg` next to the `.icon` repeats both layers over a 1024 square of the fill colour.

The SVG and README next to the `.icon` must not be copied into the app bundle; task 2 excludes them in `project.yml`.
</details>
