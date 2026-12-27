#!/usr/bin/env bash
# Build the standalone gallery. Never launch a binary without the Debug route.
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-light}
case "$mode" in
    light|dark|--verify-release) ;;
    *) echo "Usage: $0 [light|dark|--verify-release]" >&2; exit 2 ;;
esac
configuration=Debug
if [[ $mode == --verify-release ]]; then configuration=Release; fi
derived="${DESIGN_GALLERY_DERIVED_DATA:-${TMPDIR:-/tmp}/imagegallery-design-$configuration}"
xcodebuild build -project ImageGallery.xcodeproj -scheme ImageGallery \
    -configuration "$configuration" -destination platform=macOS -derivedDataPath "$derived"
app="$derived/Build/Products/$configuration/ImageGallery.app"
binary="$app/Contents/MacOS/ImageGallery"
[[ -x $binary ]]
if [[ $configuration == Release ]]; then
    # Check the entry point and any split app implementation, including new sample views.
    markers='--design-gallery|--gallery-(dark|capture)|DesignGalleryApp|GalleryFoundations|GalleryStateMatrix|GalleryMetricsComparison|gallery(Dialog|Foundations|Matrix|Density)'
    for image in "$binary" "$app"/Contents/MacOS/*.dylib; do
        [[ -f "$image" ]] || continue
        if LC_ALL=C grep -aEq -- "$markers" "$image"; then
            echo "Development entry point found in ${image##*/}" >&2
            exit 1
        else
            status=$?
            [[ $status == 1 ]] || exit "$status"
        fi
        echo "Checked ${image##*/}"
    done
    echo "Release excludes Design Gallery"
    exit 0
fi
if [[ -f $binary.debug.dylib ]]; then binary="$binary.debug.dylib"; fi
LC_ALL=C grep -aFq -- '--design-gallery' "$binary"
if [[ $mode == dark ]]; then
    open -n "$app" --args --design-gallery --gallery-dark
else
    open -n "$app" --args --design-gallery
fi
