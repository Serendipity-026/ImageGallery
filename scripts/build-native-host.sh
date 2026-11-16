#!/bin/bash
# Builds the Chromium native messaging host with swiftc.
#
# The host is a standalone standard-in/standard-out tool, so it does not need the
# Xcode project, a signing identity or a DerivedData directory: `swiftc` is
# enough to produce a runnable binary for local verification. Distribution builds
# should sign the same binary and ship it inside the app bundle
# (Contents/Helpers/ImageGalleryNativeHost) so the installer can point the
# browser's host manifest at a stable, notarized path.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${NATIVE_HOST_OUTPUT_DIR:-$ROOT/build/NativeHost}"
BINARY="$OUT_DIR/ImageGalleryNativeHost"

SOURCES=(
    "$ROOT/Shared/RemoteImageHostPolicy.swift"
    "$ROOT/NativeHost/ChromeNativeHost/NativeMessageFraming.swift"
    "$ROOT/NativeHost/ChromeNativeHost/WebImportMessageHandler.swift"
    "$ROOT/NativeHost/ChromeNativeHost/main.swift"
)

for source in "${SOURCES[@]}"; do
    if [[ ! -f "$source" ]]; then
        echo "missing source: $source" >&2
        exit 1
    fi
done

mkdir -p "$OUT_DIR"

# AppKit is linked through autolinking (main.swift imports it for NSWorkspace).
xcrun swiftc \
    -O \
    -whole-module-optimization \
    -o "$BINARY" \
    "${SOURCES[@]}"

chmod 0755 "$BINARY"
echo "built $BINARY"
