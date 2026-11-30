#!/bin/bash
# Copies the shared extension sources into every bundled Chromium extension.
#
# The picker, its stylesheet and the background service worker are identical
# across browsers, so they live in ImageGallerySafariExtension/Resources and are
# mirrored here. One of them must not be edited in place: change the source and
# re-run this script. scripts/tests/test_browser_extension_contracts.py fails
# the build when a mirror drifts.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="$ROOT/ImageGallerySafariExtension/Resources"
SHARED_FILES=("background.js" "picker.js" "picker.css" "popup.html" "popup.css" "popup.js" "scanner.js")

TARGETS=("$ROOT/BrowserExtensions/Chrome")

for target in "${TARGETS[@]}"; do
    if [[ ! -f "$target/manifest.json" ]]; then
        echo "missing manifest: $target/manifest.json" >&2
        exit 1
    fi
    for file in "${SHARED_FILES[@]}"; do
        cp "$SOURCE/$file" "$target/$file"
        echo "synced $file -> ${target#"$ROOT"/}"
    done
done
