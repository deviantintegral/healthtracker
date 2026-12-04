# Label scanning fixtures

Real product photos for evaluating nutrition label scanning (Strikethroo plan 5). Each folder is one product:

- `front.jpg`: the product front (name, brand, size).
- `panel.jpg`: the Nutrition Facts panel.

This repository is public, so every photo is processed before it is committed:

1. **Crop to the packaging.** Remove the background, and as much of hands and the surroundings as possible.
2. **Resize.** Cap fronts at 2048 px on the longest side. Keep panels at their cropped native resolution, because small label text is what OCR is tested on.
3. **Re-encode as JPEG** (quality about 85), so the photos preview on GitHub.
4. **Strip all metadata except the colour profile.** This removes GPS, capture time, camera model, and HEIC auxiliary images such as depth mattes and HDR gain maps:

   ```sh
   exiftool -all= --icc_profile:all -overwrite_original -r LabelScanningEvaluation/Fixtures
   ```

5. **Check that no GPS data is left.** The following command should print nothing:

   ```sh
   exiftool -r -if '$gps:all' -p '$Directory/$FileName' LabelScanningEvaluation/Fixtures
   ```

Expected values for each product are added with the evaluation itself (plan 5).
