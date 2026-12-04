#!/bin/bash
# Exports the screenshots and recordings from a UI test result bundle as
# PNG/MP4 files that can be embedded in PR descriptions (see the Strikethroo
# POST_EXECUTION hook). manifest.json maps the file names to attachment names.
#
# Usage: export-ui-media.sh <platform>
# Reads build/results/<platform>.xcresult and writes build/ui-media/<platform>/.
platform=$1
bundle="build/results/$platform.xcresult"
if [ -d "$bundle" ]; then
  mkdir -p "build/ui-media/$platform"
  xcrun xcresulttool export attachments \
    --path "$bundle" \
    --output-path "build/ui-media/$platform" || true
fi
find build/ui-media -type f 2>/dev/null || true
