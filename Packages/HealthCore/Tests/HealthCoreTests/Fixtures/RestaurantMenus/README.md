# Restaurant menu fixtures

Nutrition pages of **Juniper Lane Grill**, a restaurant that doesn't exist. Its
dishes and figures are invented for these tests. No real restaurant's file,
dishes or figures are committed here or anywhere in this repository: real files
are read only by the opt-in local evaluation, from a folder outside it.

Regenerate everything with `python3 make-fixtures.py` (standard library only,
deterministic). Don't edit the generated files by hand.

| Folder | Holds |
| --- | --- |
| `pages/` | Self-contained HTML, for the WebKit extractor |
| `pdfs/` | Text PDFs (PDF 1.4, Helvetica, WinAnsi), for the PDF extractor |
| `positioned/` | A `MenuDocument` each, for HealthCore's tests |
| `expected/` | The `[RestaurantMenuItem]` the fixed rules should read |

## Fixtures

| Name | Kind | Items | Exercises |
| --- | --- | --- | --- |
| `standard-en` | pdf | 60 | Six headed sections over 3 pages with the header repeated; stacked headers; "CHOLES-" over "TEROL (mg)"; % daily value columns; four indented dips under a parent; two wrapped names; `<1`. Its HTML builds the tables with JavaScript. |
| `reordered-fr` | pdf | 20 | French headers, protein before carbohydrate, decimal commas, accents |
| `no-serving-allergens` | pdf | 20 | No serving size or saturated fat; allergen marks (most cells empty); "Smart Pts", no nutrient; fibre under "Roughage (g)", which no rule should know |
| `rotated-headers` | pdf | 15 | A cover page with no table; every header rotated 90 degrees, "CHOLES-" / "TEROL" and "Total" / "Carbohydrate" on two rotated lines; units in a row under the headers; numbers centred; one wrapped name; `<1` |
| `sizes-under-dishes` | pdf | 12 | Two sections, one a page, each named level beside its rotated header; the units inside the rotated headers; names in capitals; a dish printed only beside its first size, with the sizes in a second column; one wrapped dish name; `<1`. Its HTML names every size in full. |
| `item-single` | webPage | 1 | One `<dl>` nutrient list under a heading |
| `item-lists` | webPage | 3 | Three two-column `<div>` lists, each under its own heading |
| `no-nutrition` | webPage | 0 | An ordinary page with numbers but no nutrition values |

Every fixture has all four files. `positioned/` is the generator's own layout,
not an extractor's output: for the pdf kind it is exactly what the PDF draws,
and for the web kind a plausible one-page layout. Run widths are estimated as
0.5 x font size x character count, and a run's height is its font size: titles
13, headings 10, rows 7 (lists 9), headers 6. A wrapped name's second line has
no numbers and sits 8 below the first; rows are 13 apart. A rotated run (in
`rotated-headers` and `sizes-under-dishes`) reads bottom to top, so its box is the font size wide and the
text's length tall, and a header's second line is to the right of its first.

## Expected items

- `key` is included, by the same rule as `RestaurantMenuItem.makeKey`, so a
  decoded expected item equals a read one. Nil fields are left out.
- `name` is as printed, a wrapped name joined with a space. `section` is the
  heading above the item; on the list pages, where each item has its own
  heading, it equals the name.
- `servingText` is the printed number with its unit ("219 g"), and
  `servingGrams` its value. Both are absent without a serving size.
- `<1` is read as **1**, the upper bound, as `LabelNumber.parse` reads it for
  labels.
- Percent daily value, points and allergen columns give no nutrient. Neither
  does "Roughage (g)", so `no-serving-allergens` expects no fibre.
- Energy is within 20 % of 4 x carbohydrate + 4 x protein + 9 x fat.
