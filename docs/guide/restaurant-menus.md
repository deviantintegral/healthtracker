# Restaurant menus

Import a restaurant's own nutrition information once, then search its foods and log them. HealthTracker ships no restaurant data: you give it the file or the link. This page covers importing a menu, using its foods, and keeping it up to date.

## Before you start

Find the restaurant's nutrition page or PDF. It must be one of these:

- A PDF that has text, or a web page, with a nutrition table that has a calories column.
- A page about one food that lists calories and at least two other nutrients.

We recommend the PDF when the restaurant offers both. A PDF is read as it is, while a web page can need a location or a choice that the app can't make.

## Import a menu

1. On iPhone and iPad, choose *Import Restaurant Menu…* in the *Foods* toolbar's + menu. On the Mac, choose *File* > *Import Restaurant Menu…* (⌥⌘O), or use the import menu in the *Foods* toolbar.
2. Paste a link and choose *Import*, or choose *Choose PDF…*. The *Paste* button takes a copied link or PDF.
3. [Check what was found](#check-what-was-found).
4. Choose *Save Restaurant*.

You can also start from the PDF itself. Open it in HealthTracker from Files, a share sheet or the Finder. On the Mac, you can drag it onto *Foods*, or drop or paste (⌘V) a link or a PDF on the import sheet. If you open several PDFs, or drop them on *Foods*, each one is imported in turn. Photos dropped with them open in Scan Food afterwards.

### Check what was found

Nothing is saved until you choose to. The preview shows:

- **The restaurant's name.** Change it if the app guessed wrong. Each food you use from the menu gets it as its brand.
- **How many foods were found,** and how many to check.
- **The columns.** Each shows its header and what it was read as. Choose a nutrient, *Serving Size* or *Not Used* to correct one, and the foods update.
- ***To Check*.** The foods with a problem, and why, such as energy that doesn't fit the fat, carbohydrate and protein.
- **Every food,** under the menu's own headings.

Compare a few foods with the source, starting with the ones under *To Check*. You can't edit a single value here. Edit the food once it is in *My Foods*.

Where Apple Intelligence is available, it may suggest a nutrient for a column the app doesn't recognise. The column is marked "Guess", so check it. Without Apple Intelligence, the preview says which of those columns weren't read.

A food with no serving weight on the menu can be logged only in servings, not in grams.

### When the restaurant is already saved

If the name matches a saved restaurant, you have two choices:

- *Add to Menu* updates the foods with the same name and serving, adds the new ones and keeps the rest. Use it when a menu comes in several parts. When a menu lists the same name and serving under several headings, the heading tells them apart.
- *Replace Menu…* also removes the foods this import doesn't have. It asks first. Use it for a complete newer menu.

You can undo either one.

## Use a restaurant's food

Search in *Foods* or Add Food. *Restaurant Foods* come after *My Foods*, up to 25 of them, matched on the food's name or the restaurant's.

You can also open the restaurant's menu and choose a food there. On the Mac, *Food* > *Add to My Foods…* (⌥⌘K) does the same for the selected food.

The first time you use a food, *Check Nutrition* shows its values. If one of your own foods looks like it, *Use Existing* uses yours and takes nothing from the menu. Otherwise the food is copied into *My Foods*, with the restaurant as its brand. From then on you find it under *My Foods*.

### When the menu and your copy differ

After a newer import, or after you edit your copy, the food shows under *Restaurant Foods* again. *Check Nutrition* lists the differences:

- *Update My Food* gives your food the menu's values.
- *Add as New Food* keeps your food and adds a second one.

Foods you already logged don't change.

## Manage your restaurants

With a menu saved, *Foods* has a *Restaurants* row at the top. Choose a restaurant to see its menu, search it, and see where it came from and when.

The commands for a restaurant are in its context menu in the list and in *Restaurant Actions* on its menu. On the Mac they are in the menu bar too:

| Command | Shortcut |
| --- | --- |
| *View* > *Show Restaurants* | ⌃⌘R |
| *Food* > *Rename Restaurant…* | ⌃⌘E |
| *Food* > *Import Newer Menu…* | ⌃⌘O |
| *Food* > *Delete Restaurant…* | ⌃⌘⌫ |

Changing or deleting a restaurant never changes your foods or what you logged. You can undo it.

## How it works

The app reads the document on your device by fixed rules. Apple Intelligence only ever suggests what a column holds. It never reads or changes a value.

A link's page is loaded out of sight, so a menu built by JavaScript is there. The app reads the visible text first. If that has no nutrition, it opens the collapsed sections that mention some and reads again. A link to a PDF is read as a PDF.

### Columns left out on purpose

Some columns are *Not Used*, because their numbers would be wrong as the nutrient they resemble:

- Salt, which isn't assumed to be sodium.
- Net carbohydrate, sugar alcohols and calories from fat.
- Points.
- Vitamins in IU.
- Two nutrients in one column.
- A unit that can't be right, such as cholesterol in grams.

Apple Intelligence is never asked about these. You can choose a nutrient for one yourself, but the numbers are then read as the column states them, so check them first. Percent daily values aren't read either.

## Privacy

- **No server in between.** Your device loads the link itself, over https.
- **The site sees a visit,** as it would from a browser, and its scripts run. The page's cookies and cache are dropped afterwards.
- **A PDF file isn't kept.** Only the foods read from it are saved.
- **Your menus are your data.** They sync through iCloud when sync is on, and they are in backups.

The build that can use Apple's servers for scanning may also send them an unrecognised column's header and up to three of its values. TestFlight builds don't. See [Restaurant menus for developers](../restaurant-menus.md#column-suggestions).

## Limits

Not supported:

- Scanned PDFs with no text, photos of printed menus, and PDFs locked with a password.
- Nutrition calculators, and pages that need a location, a choice or a login. The app doesn't click, scroll or follow links to other pages.
- PDFs over 20 MB or 200 pages.
- Menus in the recipe ingredient picker, Siri, Spotlight or the Apple Watch. Add the food to *My Foods* first.

Known problems, from trying a handful of Canadian restaurants' files and pages:

- **A cell that isn't one amount is left out,** and the food is flagged: two sizes ("300/600"), a percentage, or a unit that doesn't fit the nutrient.
- **A nutrient can be missing without a flag** when some pages of a menu leave out that column's header.
- **Foods can sit under the wrong heading.** Section headings turned sideways aren't read, and foods under a missed heading stay with the one before. Foods that then look alike are flagged.
- **Values are taken as printed,** including a mistaken 0. Some mistakes, such as more sugars than carbohydrate, are flagged.
- **Some pages give few values or none.** If a page only links to a PDF, import the PDF's own link.

Importing on a physical device is **unverified**, and so are Apple Intelligence's column suggestions, which have been tested only with a stand-in. [Issue #424](https://github.com/deviantintegral/healthtracker/issues/424) tracks the checks.

## Related

- [Foods and Reference Foods](foods.md)
- [Log food](log-food.md)
- [Data sources and licences](../data-sources.md#restaurant-menus)
- [Restaurant menus for developers](../restaurant-menus.md), for how it is built
