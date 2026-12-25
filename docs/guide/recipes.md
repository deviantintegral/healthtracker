# Recipes

A recipe is a dish built from foods you already have. HealthTracker works out its nutrition per serving, and you log a portion of it like any other food. This page covers building a recipe, importing one from a web page or photos, and sharing one.

## Build a recipe

1. Choose *New Recipe* in the *Foods* toolbar (in its + menu on iPhone and iPad), or *File* > *New Recipe* (⇧⌘N) on the Mac.
2. Give it a name and say how many servings it makes. *Servings* starts at 1.
3. Choose *Add Ingredient*, then a food and its amount. The picker stays open so you can add the next one, with a checkmark on the foods already in the recipe. Choose *Done* when you have them all.
4. Optionally, enter the cooked weight, so you can also log the recipe in grams.
5. Choose *Save*.

A summary shows the nutrition per serving as you go. While *Save* is off, the editor says what is missing. A recipe's nutrition comes from its ingredients, so you can't type it in.

In *Foods*, a recipe has a fork-and-knife marker: "Recipe · 4 servings · 350 kcal per serving". Opening it shows its details, with the ingredients, method and source. *Edit* opens the recipe editor, and so does a double-click on the Mac.

### Start from a meal you logged

*Save as Recipe…* in a logged meal's menu turns its foods into a new recipe. On the Mac and iPad you can select some of a meal's foods first to use only those. On the Mac, *Food* > *Save Meal as Recipe…* (⌥⇧⌘R) does the same for the selection.

The recipe editor opens with each food and its logged amount as an ingredient, and 1 serving. Its name is the meal's note, or the meal's type and date ("Lunch, 6 Dec"). Where Apple Intelligence is available, the app then suggests a dish name from the foods, such as "Chicken Caesar Salad". The suggestion replaces the name only if you haven't typed one.

Nothing is saved until you choose *Save*, and the meal itself never changes.

### Add a photo, a rating, a method and a source

- **Photo.** Take one or choose one. On the Mac you can also drop or paste it onto the editor.
- **Rating.** Tap a star to rate from 1 to 5, and tap the same star again to clear it. On the Mac, a focused rating also takes the keys 1 to 5, 0 and the arrow keys.
- **Method.** Plain text steps.
- **Source.** A web link. *Open Link* opens it in your browser. The app never downloads a stored link by itself.

*Foods* shows the photo and the stars ("★ 4").

### Use a recipe inside another recipe

A recipe can be an ingredient of another, such as a sauce in a pasta dish. The picker leaves out the recipe itself and any recipe that contains it, so a recipe can never contain itself.

## Log a recipe

A recipe logs by the serving, starting at 1. A recipe with a cooked weight can also be logged in grams.

If one ingredient doesn't list a nutrient that the others do, the recipe's total for that nutrient is incomplete. The recipe, and *Today* after you log a portion, show it with "≥".

## Import a recipe

Start from a recipe web page or from photos of one, instead of adding each ingredient by hand. On iPhone and iPad, choose *Import Recipe From a Link or Photos…* in the *Foods* toolbar's + menu. On the Mac, choose *Import Recipe* > *From a Link or Photos…* in the toolbar, or *File* > *Import Recipe…* (⌥⇧⌘N).

- **From a link.** Paste the page's link. The app downloads that one page itself, over https. There is no server, account or fee in between.
- **From photos.** Take or choose photos of a cookbook's ingredients and method pages, in order. The photos are read on your device and never kept.

The recipe editor opens filled in with the name, servings, ingredients, method and, for a link, the source.

### Match the ingredients to foods

The app matches an ingredient line to one of your foods or a Reference Food only when there is a single exact match whose serving sizes fit the amount. A matched ingredient shows the line it came from.

Other lines wait under *Needs a Food*, and *Save* stays off until none are left. For each line, do one of these:

- Use the food the app suggests, if there is one. *Use Lentils, cooked* adds it with the line's amount. A name that ends in "…" asks you for the amount first. Check the name: a suggestion can be a poor guess, so nothing is added until you choose it.
- Choose a food from the picker.
- Remove the line. *Remove All* removes every line still waiting, after asking.

A line with no amount, such as "Salt and pepper, to taste", goes to the end of the method instead, and the note at the top of the editor says so.

The matching is strict on purpose. A wrong guess would put wrong numbers in your log, and a volume fits a food only through that food's own measured size, never a guessed density. Cups and spoons are read as metric: 250, 15 and 5 ml.

### Limits of import

- Most recipe sites include a recipe block for search engines, and the app reads it directly. A page without one is read from its text by the on-device model.
- A page built only with JavaScript may show "No recipe found".
- Without Apple Intelligence, link imports with a recipe block work fully. Otherwise only lines that start with an amount are read, and the editor says so.

## Share a recipe

*Share…* sends one recipe as a `.htrecipe` file by AirDrop, Messages, Mail or Files. You find it in the recipe editor, in a recipe's context menu in *Foods*, in its details on iPhone, and under *File* > *Share Recipe…* on the Mac.

The file holds the recipe with its servings, cooked weight, method, source link and photo, every recipe nested in it, and every food its ingredients use, with their nutrition and barcodes. It leaves out what is yours: notes, favourites, ratings, dates, and the photos of plain foods.

A recipe with an ingredient that needs its amount checked can't be shared until you fix it.

### Open a shared recipe

Open the file from Files or the Finder, or choose *Import Recipe File…*: under *File* (⌘O) or the toolbar's *Import Recipe* menu on the Mac, and in the *Foods* toolbar's + menu on iPhone and iPad. A review sheet shows the recipe and its nutrition before anything is saved.

Your own foods are reused, never overwritten:

- A Reference Food comes from the app's own copy of it.
- A food with the same barcode as one of yours is yours.
- A food that looks like one of yours is used only if you choose it.
- Anything else is added as a new food.

The recipe is always added as a new recipe, under a name you can change in the review. If you already have a recipe with that name, the review suggests the next free one ("Chili 2"). To look at yours instead, choose *Open Your Recipe*, which imports nothing.

The whole import is one undo step.

## How it works

### When an ingredient changes

Saving a recipe, or editing any food in it, recalculates every recipe that contains it, nested ones included, as one undo step. Portions you already logged don't change.

Sometimes a food's new label can't convert an ingredient's amount: for example 80 g, after the food's serving loses its weight. That ingredient keeps its previous values, and the recipe's row in *Foods* says "Check amount: ‹ingredient›" until you fix the amount in the recipe editor or change the label back.

### When an ingredient is deleted

Deleting a food keeps it in the recipes that used it as "Name (deleted)", with unchanged nutrition. Deleting a recipe keeps its logged portions.

### A recipe made from a meal

The ingredients use the foods' current labels, so the recipe's nutrition can differ from the meal's. A food deleted since it was logged stays as "Name (deleted)", with the values it was logged with. Quick Calories entries are left out.

## Related

- [Foods and Reference Foods](foods.md)
- [Log food](log-food.md)
- [Backup format](../backup-format.md#shared-recipe-files), for what a `.htrecipe` file contains
