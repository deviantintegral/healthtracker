#!/usr/bin/env bash
# Checks what the built apps carry (plan 41, issue #152):
# - the iOS or Mac app has HealthCore_HealthCoreReferenceData.bundle with
#   ReferenceFoods.json and the barcode files;
# - no app has a HealthCore_HealthCore.bundle (HealthCore has no resources);
# - on iOS, the embedded Apple Watch app has no data file and no HealthCore
#   resource bundle, since it links HealthCore only, and carries its
#   complications' PlugIns/HealthTrackerWatchWidgets.appex.
#
# Usage: check-app-bundles.sh ios|macos [PRODUCTS_DIR]
# PRODUCTS_DIR defaults to the newest HealthTracker DerivedData's
# Build/Products/Debug-iphonesimulator (ios) or Build/Products/Debug (macos).
set -euo pipefail

platform=${1:?usage: check-app-bundles.sh ios|macos [PRODUCTS_DIR]}
case "$platform" in
ios) configuration=Debug-iphonesimulator ;;
macos) configuration=Debug ;;
*)
    echo "usage: check-app-bundles.sh ios|macos [PRODUCTS_DIR]" >&2
    exit 2
    ;;
esac

products=${2:-}
if [ -z "$products" ]; then
    # The newest DerivedData folder for the project, if there are several.
    # shellcheck disable=SC2012
    products=$(ls -dt "$HOME"/Library/Developer/Xcode/DerivedData/HealthTracker-*/Build/Products/"$configuration" 2>/dev/null | head -n 1 || true)
fi

failures=0
fail() {
    echo "::error title=App bundle contents::$1"
    failures=$((failures + 1))
}

app="$products/HealthTracker.app"
if [ -z "$products" ] || [ ! -d "$app" ]; then
    fail "No built HealthTracker.app in '${products:-DerivedData}'."
    exit 1
fi

if [ "$platform" = macos ]; then
    resources="$app/Contents/Resources"
else
    resources="$app"
fi

data="$resources/HealthCore_HealthCoreReferenceData.bundle"
if [ ! -d "$data" ]; then
    fail "HealthTracker.app ($platform) has no HealthCore_HealthCoreReferenceData.bundle."
else
    if [ -z "$(find "$data" -type f -name ReferenceFoods.json)" ]; then
        fail "HealthCore_HealthCoreReferenceData.bundle ($platform) has no ReferenceFoods.json."
    fi
    barcodes=$(find "$data" -type f -name 'Barcodes-*' | wc -l | tr -d ' ')
    if [ "$barcodes" -lt 2 ]; then
        fail "HealthCore_HealthCoreReferenceData.bundle ($platform) has $barcodes barcode files; expected at least 2."
    fi
fi

if [ -n "$(find "$app" -type d -name 'HealthCore_HealthCore.bundle')" ]; then
    fail "HealthTracker.app ($platform) has a HealthCore_HealthCore.bundle: HealthCore must have no resources."
fi

echo "HealthTracker.app ($platform): $(du -sh "$app" | cut -f1)"

if [ "$platform" = ios ]; then
    watch="$app/Watch/HealthTrackerWatch.app"
    if [ ! -d "$watch" ]; then
        fail "HealthTracker.app has no embedded Watch/HealthTrackerWatch.app."
    else
        found=$(find "$watch" \( -name 'HealthCore_*.bundle' -o -name 'ReferenceFoods.json' -o -name 'Barcodes-*' \) -print)
        if [ -n "$found" ]; then
            fail "The watch app carries bundled data, which it must not (link HealthCore only): $(echo "$found" | tr '\n' ' ')"
        fi
        if [ ! -d "$watch/PlugIns/HealthTrackerWatchWidgets.appex" ]; then
            fail "The embedded watch app has no PlugIns/HealthTrackerWatchWidgets.appex (its complications)."
        fi
        echo "HealthTrackerWatch.app: $(du -sh "$watch" | cut -f1)"
    fi
fi

if [ "$failures" -gt 0 ]; then
    exit 1
fi
echo "App bundle contents are as expected ($platform)."
