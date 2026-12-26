# Foods and Reference Foods

*Foods* holds two kinds of food. *My Foods* are yours: foods you typed in, scanned or copied, and your recipes. *Reference Foods* are a read-only catalogue of about 22,000 foods that ships inside the app. This page covers both, and how to tidy up duplicates.

## Add a food of your own

- **Type it in.** Choose *New Food* in *Foods* (in its + menu on iPhone and iPad, and *File* > *New Food*, ⌃⌘N, on the Mac) and enter the label's values as printed. The form always shows the nutrients most labels print, and keeps the rest under *More Nutrients*.
- **Scan it.** Choose *Scan Food* to read a barcode or photograph the label. See [Scan a food](scan-food.md).
- **Copy a Reference Food.** See [Use a Reference Food](#use-a-reference-food).
- **Build a recipe.** See [Recipes](recipes.md).
- **Take it from a restaurant's menu.** See [Restaurant menus](restaurant-menus.md).

While you type a new food's name, the form looks for a food with the same name. If it finds one, "You already have…" appears under *Brand*. *Show Food* closes the form without saving, scrolls to that food and shows its details.

## Find a food

Searching in *Foods*, Add Food or Add Ingredient looks through *My Foods* and the Reference Foods together. In *Foods* and Add Food the search field says "Search All Foods". *My Foods* come first, then *Restaurant Foods* when a [saved menu](restaurant-menus.md) matches (not in Add Ingredient), then the Reference Foods. On iPhone and iPad, *Foods* also says what a search covers before you type.

- **My Foods** are listed closest name first, so "milk" finds Milk, then Milk, 2%, then Oat Milk. In Add Food, favourites and the foods you logged most recently come next.
- **Reference Foods** show up to 50 matches, best first. Each is tagged with its source: Canada, USDA Foundation, USDA SR Legacy, USDA Survey or UK. Your region's source comes first among equal matches.

A search shows "Searching Reference Foods…" until those results are in.

To see only your starred foods, filter *Foods* to favourites.

### See a food's details

On iPhone, tap a food or recipe to open its details: its servings and nutrients, a recipe's photo, ingredients, method and source, a food's notes, or a Reference Food's portions. *Edit* at the top opens its editor.

On the Mac and iPad, the inspector shows the same details for the selected food, with *Edit…* for its editor. On iPad, a tap also shows the inspector if it was hidden.

*Log…* in the details logs the food to today without leaving *Foods*. See [Log from Foods](log-food.md#log-from-foods).

### How Reference Food results are ordered

The catalogue has many rows for one word, so the order follows a few rules:

- A plain search for a common staple ("milk", "egg", "rice", "apple", "orange juice" and about a dozen more) shows its everyday forms first, such as fluid 2% milk.
- Processed forms (condensed, dried, powdered, instant, mixes) come after plain ones, unless you search for that word.
- When the best matches don't all fit, the 50 places are shared between the sources, so each source's closest match is shown.
- Within USDA, survey dishes come after USDA's other foods of the same match, so a dish doesn't push out an ingredient.
- Some sources put a group before the name, as in "Grains, barley, pearled" or "Fish, salmon". Such a row ranks as if its name started with the food.
- USDA survey foods also match by category, so "chicken stir fry" finds the dishes in "Stir-fry and soy-based sauce mixtures", after every match by name.

## Use a Reference Food

Log a Reference Food, add it to a recipe, star it, or choose *Add to My Foods* (⌥⌘K on the Mac). Any of these copies it into *My Foods* the first time. Later uses reuse that copy.

The copy is an ordinary food that remembers where it came from: its form shows a read-only *Source* row. Edit it like any other food.

A Reference Food's row shows the energy of one item when its source has such a portion: "95 kcal per 1 medium fruit (182 g)" for the Canadian apple. Other rows show energy per 100 g.

### What the catalogue holds

The catalogue has 22,443 foods from three public sources: the Canadian Nutrient File, USDA FoodData Central and the UK's CoFID. It holds every row of each source that states an energy value: staples, mixed dishes, fast food and restaurant food, snacks, cereals, baked goods, soups and sauces, baby foods and alcoholic drinks.

Things worth knowing when a value surprises you:

- **Values are as published.** HealthTracker never changes a source's values and never merges values between sources.
- **USDA survey foods are US recipes.** The 5,431 foods from USDA's survey data are foods as Americans eat them, such as stir-fries, sandwiches and lattes, with household portions such as "1 cup".
- **Brand names are old data.** Some Canadian and USDA rows name a brand. They are manufacturer data from the time the source was published.
- **UK carbohydrate excludes fibre.** UK foods say so: "UK figures exclude fibre."
- **UK foods "weighed with" bone, skin or stones** give values per 100 g of the food as weighed, as their names say.
- **Unknown isn't zero.** When a source doesn't state a nutrient, the food has no value for it. A UK "trace" amount is recorded as 0.

The app makes no network request for Reference Foods. Credits and licences are under *Settings* > *About* > *Food Data Sources*, and *Help* > *Food Data Sources* on the Mac. The full list is in [Data sources and licences](../data-sources.md).

## Deal with duplicates

### When a scan matches a food you have

A scan's review lists up to three look-alike foods under *Possible Duplicate*. See [Scan a food](scan-food.md#when-the-scan-matches-a-food-you-have).

### Merge foods

To combine duplicates you already have:

1. Select two or more foods in *Foods*.
2. Choose *Merge Foods…*: the context menu anywhere, the bottom bar in Edit mode on iPhone and iPad, or *Edit* > *Merge Foods…* (⇧⌘M) on the Mac.
3. Pick the food to keep.

The kept food takes over everything the others had:

- Every logged entry of the others now points to it. Their logged nutrition doesn't change.
- Its blank photo, brand and notes are filled from the others. An unrated recipe takes another recipe's rating.
- It becomes a favourite if any of them was one.
- Recipes that used the others use it instead, and are recalculated.

The others are removed. *Undo* reverses the whole merge in one step.

HealthTracker refuses a merge that would make a recipe contain itself, such as merging one of a recipe's ingredients into the recipe.

With iCloud sync, another device may log one of the merged-away foods before it hears about the merge. That entry keeps its logged nutrition but loses its link to a food. Merge again if that matters.

## Delete a food

Delete a food from its context menu, with a swipe, or with Delete on the Mac. If a recipe contains the food, or you have logged it, the app asks first and says how many recipes and logs use it.

Deleting a food never changes your history:

- Logged entries keep the nutrition they were logged with.
- A recipe that used the food keeps the ingredient as "Name (deleted)", with unchanged nutrition.
- Deleting a recipe keeps its logged portions.

## See a food's photos

A scanned food keeps a photo of the product front and of its nutrition panel. A recipe can have a photo of the dish.

- *Show Photo* (or *Show Photos*) in a food's context menu opens them in Quick Look, front first.
- On the Mac, *File* > *Quick Look Photo* (⌘Y) and the Space bar do the same for the selection.
- Clicking or tapping the photo in the inspector opens it too.

## Related

- [Log food](log-food.md)
- [Scan a food](scan-food.md)
- [Recipes](recipes.md)
- [Data sources and licences](../data-sources.md)
