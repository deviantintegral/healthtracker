# Scan a food

*Scan Food* adds a packaged food without typing its label in. It starts with the barcode. If the app doesn't know the barcode, you photograph the package and the app reads the label on your device.

## Before you start

- Barcodes work on every iPhone, iPad and Mac.
- Reading a label from photos needs Apple Intelligence: a device that supports it, such as any iPhone 16 or an Apple silicon Mac, with Apple Intelligence turned on. Without it the photos are kept, and you fill the form in by hand from them.

## Scan a barcode

1. Choose *Scan Food* in the *Foods* toolbar, or in Add Food in the Log. On the Mac you can also choose *File* > *Scan Food…* (⇧⌘O).
2. Point the camera at the barcode.

What happens next depends on where the barcode is known:

| The barcode is… | What you get |
| --- | --- |
| On one of your own foods | That food opens. From Add Food, you go straight to its amount. Your own foods always win over bundled data. |
| In the app's bundled barcode data | *Product Found*, with the product's name, brand and nutrition ready to save. |
| Not known | The photo step, to read the label instead. |

If the product has no barcode, or it won't read, choose *No Barcode* to go straight to the photos.

### Save a product the app found

*Product Found* shows the name and brand, which you can edit, the barcode and its source, and the nutrition the data holds. A dash marks a value the data doesn't have.

- *Save* adds the product to your foods at once.
- *Already in Your Foods?* appears when one of your foods looks like the product. *Use Existing* adds the barcode to that food instead of making a new one.
- *Front* and *Nutrition Panel* photos are optional. The front is kept as the food's photo.

We recommend adding a photo of the nutrition panel and choosing *Save and Check Label*. The bundled values are entered by volunteers (Open Food Facts) or manufacturers (USDA), and either can be wrong or out of date. The label on the package in your hand is the better source. See [Check a product against its label](#check-a-product-against-its-label).

### Type a barcode that won't scan

- *Enter Barcode…*, at the barcode step, takes the digits printed under the barcode.
- *Edit Barcode…*, on *Product Found* and in a scan's review, corrects a misread one.

The app checks the digits first and refuses a wrong length or check digit, with the reason. In *Scan Food* it then looks the barcode up as if you had scanned it. In a scan's review it only matches the barcode against your own foods (*Possible Duplicate*): the values read from the label are never replaced by a product's. A saved food's barcode can't be changed.

## Photograph the label

1. Take or choose a photo of the product front. The camera opens only when you choose *Take Photo*.
2. Take or choose a photo of the Nutrition Facts panel.
3. Choose *Read Label*.

The app reads the text in both photos, then fills in a draft: the name a shopper would use ("Doritos Nacho Cheese", not "Nacho Cheese"), the brand, the serving sizes and the nutrients as printed. Everything happens on your device.

### Review the draft

The food form opens filled in, with the photos alongside. Nothing is saved until you choose *Save*.

Check the marked fields. A section at the top, such as "3 values to check", lists them, and each row scrolls to its field. Each mark says why, for example:

- The value was taken from the label's text because the reading missed it or differed.
- The label's text didn't confirm the value.
- A word in the name or brand wasn't found on the package.
- The brand looks like a well-known one without its spaces, such as "Oldelpaso" for Old El Paso. Type the right name in: the app doesn't change it for you.
- The brand is a phrase packages use as a claim, such as "Family Recipe".
- The numbers don't add up, such as energy that doesn't match the fat, carbohydrate and protein.

On iPhone, *Compare with Photos* opens the photos in Quick Look. Saving keeps both photos with the food.

### Where the draft waits

- **From *Foods*,** *Read Label* doesn't make you wait. The scan goes to *To Review* at the top of *Foods*, shows "Reading the label…", and is read in the background. Scan the next item straight away. Open a finished scan from *To Review*: *Review…* in its menu, or *Food* > *Review Scan…* (⇧⌘R) on the Mac.
- **From Add Food,** the label is read right away, because you are about to log the food. You go from the review to the amount.

The *Foods* tab (or sidebar row on the Mac) shows a badge with the number of scans that need you. Scans are read one at a time, on the device that took the photos, while the app is open. Your other devices show "Scanning on another device".

A scan that failed can be rescanned, or filled in by hand from its photos. Swipe a scan, or press Delete on the Mac, to dismiss it.

## When the scan matches a food you have

If the scan looks like a food you already have, the review lists up to three of them under *Possible Duplicate*. For each you can choose:

- *Use Existing*: drop the scan and use that food.
- *Update Existing*: replace that food's nutrition, serving sizes and photo with the scan's. Its name, brand and notes stay, and so does your history: each logged entry keeps the nutrition it was logged with.
- *Save*: keep the scan as a new food.

Matching ignores case, accents and word order, doesn't mind a missing brand, and compares nutrition per 100 g or 100 ml. Recipes are never offered as duplicates.

## Check a product against its label

*Save and Check Label* saves the product, then reads your panel photo in the background and compares it with the saved values.

- If the label matches, the check clears by itself.
- If it differs, "Label check: ‹food›" waits in *To Review*. Open it to see the saved and scanned values side by side.

"Check the photo" marks any change of more than 20%, because a change that big is more often a misread than a wrong entry. Then choose:

- *Apply Scanned Label* to take the values the scan read and add the label's new serving sizes. Values the scan didn't read are kept. It isn't offered when the saved values can't be converted to the label's serving, because that serving has no weight or volume.
- *Keep Saved Values* to drop the check.

Both can be undone, and neither changes what you already logged.

## Scan on the Mac

- **Barcode.** *Scan with Camera…* reads the barcode live from the built-in camera, a USB camera or a nearby iPhone, and closes on the first valid one. You can also choose, drop or paste a photo that shows the barcode.
- **Photos.** The photo step has a *Front* slot and a *Nutrition Panel* slot, each with *Choose File…*, *Choose from Photos…* and *Take Photo…*. Photos you drop or paste fill the empty slot. When two arrive together, the Mac guesses which is the panel, and *Swap Front and Panel* fixes a wrong guess.
- **Cameras.** *Take Photo…* shows a live preview and a menu of every camera the Mac can see, including an iPhone used with Continuity Camera. The first time, macOS asks for camera access.
- **Without opening the sheet.** Drop or paste (⌘V) photos on the *Foods* list, or choose *File* > *Import from iPhone or iPad*.

| Command | Shortcut |
| --- | --- |
| *File* > *Scan Food…* | ⇧⌘O |
| *Food* > *Review Scan…* (opens the first finished scan) | ⇧⌘R |
| *Food* > *Rescan* (reads the selected scans again) | ⌥⌘R |

## Add a barcode to a food you have

A food with no barcode has *Add Barcode…* in its form (*Edit Food*). The barcode step opens, and the code is kept on the food so the next scan finds it. Nothing is looked up, and a code that another food already has is refused, with that food's name.

When the bundled data has the barcode, the form shows *Listed In* with the source and its licence. That says only that the barcode is in that source. The food's values may still be your own.

## Privacy

- **No network.** The app never looks a barcode up over the network. The barcode data is inside the app.
- **Photos are read on your device.**
- **What is kept.** A saved food keeps its front and panel photos. They sync through iCloud with the food when sync is on, and they are in backups.
- **Photos waiting in *To Review*** are stored, and synced when iCloud sync is on, so a scan taken on the iPhone can be reviewed on the Mac. Reviewing or dismissing the scan deletes them.
- **Photos taken in Add Food** are dropped when the sheet closes, unless you save the food.
- **A photo used only for its barcode is never kept.**

## Limits

- **The reading can be wrong.** Accuracy has been measured on five products only. Check the marked fields, and the rest when a value looks odd. A wrong name isn't always marked: the app can't tell when the words are on the package but in the wrong order, or describe the product instead of naming it.
- **Coverage.** The bundled data has about 27,000 Canadian products and about 423,000 US products. Roughly three in four scans of Canadian products and half of scans of US products find a match. The rest go to the photos.
- **In-store barcodes** on price and weight stickers are never looked up or kept.
- **One language.** When a label prints the name in two languages, the draft uses the app's language, which is English today.

## Related

- [Foods and Reference Foods](foods.md)
- [Log food](log-food.md)
- [Data sources and licences](../data-sources.md)
- [Label scanning and barcodes](../label-scanning.md), for how it is built
