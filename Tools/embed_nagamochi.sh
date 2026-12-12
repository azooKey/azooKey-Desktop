#!/bin/sh
set -eu

# This phase runs before Xcode signs the app.
library_dir="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH"
resource_dir="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
if [ -z "${NAGAMOCHI_ASSETS_DIR:-}" ]; then
    rm -f "$library_dir/libazk-nagamochi.dylib" \
        "$resource_dir/Nagamochi-LLAMA-LICENSE" \
        "$resource_dir/nagamochi-stage2-Q5_K_M.gguf"
    exit 0
fi

for name in libazk-nagamochi.dylib LLAMA-LICENSE nagamochi-stage2-Q5_K_M.gguf; do
    if [ ! -f "$NAGAMOCHI_ASSETS_DIR/$name" ]; then
        printf 'error: Missing Nagamochi asset: %s\n' "$name" >&2
        exit 1
    fi
done

/usr/bin/lipo -verify_arch arm64 "$NAGAMOCHI_ASSETS_DIR/libazk-nagamochi.dylib"
mkdir -p "$library_dir" "$resource_dir"
cp -f "$NAGAMOCHI_ASSETS_DIR/libazk-nagamochi.dylib" "$library_dir/"
cp -f "$NAGAMOCHI_ASSETS_DIR/LLAMA-LICENSE" "$resource_dir/Nagamochi-LLAMA-LICENSE"
cp -f "$NAGAMOCHI_ASSETS_DIR/nagamochi-stage2-Q5_K_M.gguf" "$resource_dir/"

if [ "${CODE_SIGNING_ALLOWED:-NO}" = YES ] && [ -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]; then
    /usr/bin/codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" --timestamp=none "$library_dir/libazk-nagamochi.dylib"
fi
