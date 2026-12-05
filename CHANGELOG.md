# Changelog

## 0.1.0 (2026-12-05)


### Features

* add native app shell and SwiftData storage with build-flag iCloud sync ([#21](https://github.com/deviantintegral/healthtracker/issues/21)) ([8e2445c](https://github.com/deviantintegral/healthtracker/commit/8e2445c98c275236cccef157586449c3e4c518a6))
* add the nutrition data model and basic logging UI ([#22](https://github.com/deviantintegral/healthtracker/issues/22)) ([fdf2dbb](https://github.com/deviantintegral/healthtracker/commit/fdf2dbb1cc029ae593b204627076abe9886bcf3f))
* **backup:** add Fresh Start to empty the app's data ([#137](https://github.com/deviantintegral/healthtracker/issues/137)) ([b01ed88](https://github.com/deviantintegral/healthtracker/commit/b01ed88f5ecdae9e37273574ca458425ab3f9f49))
* **backup:** export, CSV and restore from backup ([#37](https://github.com/deviantintegral/healthtracker/issues/37)) ([2f28e3b](https://github.com/deviantintegral/healthtracker/commit/2f28e3b325aab997266932c8802d0a0b3106507a))
* **foods:** bundled reference foods from CNF, USDA and CoFID ([#76](https://github.com/deviantintegral/healthtracker/issues/76)) ([3ce6a03](https://github.com/deviantintegral/healthtracker/commit/3ce6a03ad09a73d67bc5b0ab5660ec316a6970ed))
* **foods:** Canadian barcode fast path ([#142](https://github.com/deviantintegral/healthtracker/issues/142)) ([c67a5bb](https://github.com/deviantintegral/healthtracker/commit/c67a5bb926302acc30c0ed124c63a9275b54e702))
* **foods:** detect duplicate foods when scanning and add Merge Foods ([#50](https://github.com/deviantintegral/healthtracker/issues/50)) ([edfc2fe](https://github.com/deviantintegral/healthtracker/commit/edfc2fe6b1545f2fcab7e5af2b72c3aa6a4876d5))
* **log:** add quick logging with recents, favourites, Log Again and meal copy and paste ([#49](https://github.com/deviantintegral/healthtracker/issues/49)) ([27eed90](https://github.com/deviantintegral/healthtracker/commit/27eed90f615dcce2e3e356c9046a6cadb77cab30))
* **log:** show empty meals in the Log and save a meal with its first food ([#64](https://github.com/deviantintegral/healthtracker/issues/64)) ([f606867](https://github.com/deviantintegral/healthtracker/commit/f606867f61c3509f76fe8f649f4ccb2eb8be3ff7))
* **recipes:** build recipes from foods, nest them and log a portion ([#53](https://github.com/deviantintegral/healthtracker/issues/53)) ([8b5eb29](https://github.com/deviantintegral/healthtracker/commit/8b5eb29d588aeab4d6ac74e53a6322a8ac1cdaa9))
* **recipes:** flag recipes with stale ingredients in Foods ([#146](https://github.com/deviantintegral/healthtracker/issues/146)) ([e19fb85](https://github.com/deviantintegral/healthtracker/commit/e19fb855c5057574638d182101e993b8d21e9e14))
* **reference-foods:** add USDA FNDDS survey foods ([#145](https://github.com/deviantintegral/healthtracker/issues/145)) ([b2e742c](https://github.com/deviantintegral/healthtracker/commit/b2e742c530c014abeb5b191739522a85bec71720))
* **reference-foods:** ship every row of CNF, USDA and CoFID ([#139](https://github.com/deviantintegral/healthtracker/issues/139)) ([a752a8a](https://github.com/deviantintegral/healthtracker/commit/a752a8ac4e01a96d25634abc240b681669e8293b))
* **reminders:** add optional logging reminders on iPhone and iPad ([#67](https://github.com/deviantintegral/healthtracker/issues/67)) ([eee3cdd](https://github.com/deviantintegral/healthtracker/commit/eee3cdd74733c3c37f99f0beb407f536823632a7))
* **scan:** add on-device AI nutrition label scanning ([#25](https://github.com/deviantintegral/healthtracker/issues/25)) ([682556d](https://github.com/deviantintegral/healthtracker/commit/682556d543e8491efdcf019af638ef9ac0ec2824))
* **scan:** Mac photo import per slot and Mac cameras ([#135](https://github.com/deviantintegral/healthtracker/issues/135)) ([70a1d7a](https://github.com/deviantintegral/healthtracker/commit/70a1d7af8d326a2ce111785fa1e686aaf0c3db3c))
* set up HealthTracker project with HealthCore, XcodeGen app and CI ([#1](https://github.com/deviantintegral/healthtracker/issues/1)) ([e0cf756](https://github.com/deviantintegral/healthtracker/commit/e0cf7561e4495b19fa177e2a3475b445506ddbcb))
* **settings:** sync unit preferences through iCloud ([#133](https://github.com/deviantintegral/healthtracker/issues/133)) ([894e6f2](https://github.com/deviantintegral/healthtracker/commit/894e6f206621595d9e45f544e080b30df28754b4))
* **siri:** add Siri conversational logging with App Intents ([#65](https://github.com/deviantintegral/healthtracker/issues/65)) ([5f6cf82](https://github.com/deviantintegral/healthtracker/commit/5f6cf8224fa90d2d16c08fd3c6928e71230b7ccb))
* sync weight, food and Active Energy with Apple Health ([#23](https://github.com/deviantintegral/healthtracker/issues/23)) ([b77c594](https://github.com/deviantintegral/healthtracker/commit/b77c5947cc061f3820528f6e46bb9ab78012cf5a))
* **today:** open Settings from Today when no goal is set ([#58](https://github.com/deviantintegral/healthtracker/issues/58)) ([f1040a8](https://github.com/deviantintegral/healthtracker/commit/f1040a809b2927fee9d5ef3c68d7f790bb66afa7))
* **trends:** add a Trends section with weight, calorie and macro charts ([#36](https://github.com/deviantintegral/healthtracker/issues/36)) ([1291ec6](https://github.com/deviantintegral/healthtracker/commit/1291ec6c5f4078006e47e55324df0ad24023632e))


### Bug Fixes

* **ci:** boot the iOS Simulator before xcodebuild starts testing ([#51](https://github.com/deviantintegral/healthtracker/issues/51)) ([5230037](https://github.com/deviantintegral/healthtracker/commit/52300374553aed29c98f613a233dab183dd6ae6e))
* **ci:** cap the macOS test step at 35 minutes ([#78](https://github.com/deviantintegral/healthtracker/issues/78)) ([3f35584](https://github.com/deviantintegral/healthtracker/commit/3f355844aa01ea4c78565c7e47c22c7cb1b09129))
* **ci:** delete unused simulator runtimes before testing ([#48](https://github.com/deviantintegral/healthtracker/issues/48)) ([9f275e3](https://github.com/deviantintegral/healthtracker/commit/9f275e36007484601942a68fac977a005c95650b))
* **ci:** make the first CI run pass on the iOS Simulator and macOS ([#14](https://github.com/deviantintegral/healthtracker/issues/14)) ([eeea58c](https://github.com/deviantintegral/healthtracker/commit/eeea58ca6dce27d15fe3157be8f9d77a9c2b2ef3))
* **ci:** retry iOS tests once when the simulator's test manager stalls ([#55](https://github.com/deviantintegral/healthtracker/issues/55)) ([f5ac1fb](https://github.com/deviantintegral/healthtracker/commit/f5ac1fbd69184100921823a3606091431cb1f42d))
* **ci:** run CI for every merge to main instead of cancelling it ([#63](https://github.com/deviantintegral/healthtracker/issues/63)) ([8643e97](https://github.com/deviantintegral/healthtracker/commit/8643e977bc37ea1e25fccd62384d2c509ff3b00b))
* **ci:** run UI tests at midday so they never cross midnight ([#44](https://github.com/deviantintegral/healthtracker/issues/44)) ([88bb15b](https://github.com/deviantintegral/healthtracker/commit/88bb15b7baf3e1a26101b82450404d81f5a550c1))
* **ci:** stop XCTest's log flood from stalling the app in UI tests ([#42](https://github.com/deviantintegral/healthtracker/issues/42)) ([bfe6bc6](https://github.com/deviantintegral/healthtracker/commit/bfe6bc68353e582514fa9790daafb934a301863c))
* **dev:** keep Xcode compressed only when installing from a .xip ([#72](https://github.com/deviantintegral/healthtracker/issues/72)) ([c2054bf](https://github.com/deviantintegral/healthtracker/commit/c2054bf9846cd0baf944d68745d6a605f262418c))
* **foods:** open the macOS food form with the name row visible ([#75](https://github.com/deviantintegral/healthtracker/issues/75)) ([861765a](https://github.com/deviantintegral/healthtracker/commit/861765a03d8b9b98527b1fc22ba481937248fb89))
* **health:** clean up revoked nutrient samples, prune weights after an anchor reset, derive migrated sync IDs ([#138](https://github.com/deviantintegral/healthtracker/issues/138)) ([984310e](https://github.com/deviantintegral/healthtracker/commit/984310e086d3c28141f866787f8da6e5fb2da6ce))
* **log:** keep the Log Again confirmation until the user acts on it ([#70](https://github.com/deviantintegral/healthtracker/issues/70)) ([26d81de](https://github.com/deviantintegral/healthtracker/commit/26d81de0dfb482955ec9121a0bc8ce526b52a856))
* **log:** move the Log to the new day at midnight ([#43](https://github.com/deviantintegral/healthtracker/issues/43)) ([85e5922](https://github.com/deviantintegral/healthtracker/commit/85e5922150f4221776976b9cc706bffa5ec7c6c0))
* **log:** show Log's title on iOS ([#31](https://github.com/deviantintegral/healthtracker/issues/31)) ([fed4269](https://github.com/deviantintegral/healthtracker/commit/fed426964e4e9a975045650ec6a86ec2381f85fa))
* **macos:** present sheets from toolbar + buttons ([#41](https://github.com/deviantintegral/healthtracker/issues/41)) ([a4a2dc5](https://github.com/deviantintegral/healthtracker/commit/a4a2dc5196f707df44bd8bc26495f33a20b075bc))
* **release:** start versioning at 0.1.0 ([#18](https://github.com/deviantintegral/healthtracker/issues/18)) ([8143e95](https://github.com/deviantintegral/healthtracker/commit/8143e95cad5ba393b95e4da033c297d10cf5e6e8))
* **scan:** present the camera once, outside the capture form ([#57](https://github.com/deviantintegral/healthtracker/issues/57)) ([2bd1f9c](https://github.com/deviantintegral/healthtracker/commit/2bd1f9c55f49b1ef5edb83df77b2eea8bafe400d))
* **ui-tests:** close system alerts on the Mac VMs before each job ([#79](https://github.com/deviantintegral/healthtracker/issues/79)) ([2cf8670](https://github.com/deviantintegral/healthtracker/commit/2cf867033c18ec4c7b531868fdff2e888882ed10))
* **undo:** record undo in the app so undone edits are saved ([#38](https://github.com/deviantintegral/healthtracker/issues/38)) ([9ff7e96](https://github.com/deviantintegral/healthtracker/commit/9ff7e96518180cce06cba48084ad0cd6dbe7378b))
* **weight:** drop the "Delete in the Health app" hint on Health weights ([#60](https://github.com/deviantintegral/healthtracker/issues/60)) ([80f8e3c](https://github.com/deviantintegral/healthtracker/commit/80f8e3ca9b624a54a0f070c154a0c97cb0db1eea))


### Performance Improvements

* **ui-tests:** stop paying a second per wait in the UI tests ([#71](https://github.com/deviantintegral/healthtracker/issues/71)) ([013a46a](https://github.com/deviantintegral/healthtracker/commit/013a46aa896be90102f8ccd2d7e67facf1e2d9d5))
