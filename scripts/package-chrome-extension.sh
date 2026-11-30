#!/bin/bash
# Builds the zip a Chrome Web Store upload expects.
#
# The store rejects a package whose manifest is not at the archive root, whose
# declared icons are missing or not the pixel size they claim, or whose version
# and identity disagree with what the app derives. Every one of those is checked
# here, so a rejected upload is caught locally instead of after a review cycle.
#
# The manifest is read, never duplicated: `key` has to stay in the package,
# because the host manifest's `allowed_origins` depends on the ID derived from
# it. Dropping it to "clean up" the upload silently changes the extension ID and
# every registered host starts answering `hostForbidden`.
#
# Usage:
#   scripts/package-chrome-extension.sh            # writes build/store/<name>-<version>.zip
#   scripts/package-chrome-extension.sh --verify   # checks the folder, writes nothing
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="$ROOT/BrowserExtensions/Chrome"
OUTPUT_DIRECTORY="$ROOT/build/store"
MANIFEST="$SOURCE/manifest.json"

verify_only=0
if [[ "${1:-}" == "--verify" ]]; then
    verify_only=1
elif [[ $# -gt 0 ]]; then
    echo "unknown argument: $1" >&2
    exit 1
fi

if [[ ! -f "$MANIFEST" ]]; then
    echo "missing manifest: $MANIFEST" >&2
    exit 1
fi

# Rereads width and height straight out of IHDR: the store compares the declared
# icon size against the real one, and a mismatch fails silently in the browser
# (a generic mark in the toolbar) long before the upload complains.
python3 - "$SOURCE" <<'PY'
import json
import sys
from pathlib import Path

source = Path(sys.argv[1])
manifest = json.loads((source / "manifest.json").read_text(encoding="utf-8"))
problems = []

if manifest.get("manifest_version") != 3:
    problems.append(f"manifest_version is {manifest.get('manifest_version')!r}, not 3")

version = manifest.get("version")
if not isinstance(version, str) or not version:
    problems.append("version is missing")

name = manifest.get("name")
if not isinstance(name, str) or not name:
    problems.append("name is missing")

# The ID is derived from this key, so a package without it installs as a
# different extension than the one every host manifest admits.
if not manifest.get("key"):
    problems.append("key is missing — the extension ID would change after upload")

icons = manifest.get("icons")
if not isinstance(icons, dict) or not icons:
    problems.append("icons are missing")
else:
    if "128" not in icons:
        problems.append("the store requires a 128x128 listing icon")
    for size, relative in icons.items():
        path = source / relative
        if not path.is_file():
            problems.append(f"icon {relative} does not exist")
            continue
        header = path.read_bytes()[:24]
        if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
            problems.append(f"{relative} is not a PNG")
            continue
        width = int.from_bytes(header[16:20], "big")
        height = int.from_bytes(header[20:24], "big")
        if (width, height) != (int(size), int(size)):
            problems.append(f"{relative} is {width}x{height}, declared as {size}x{size}")

# Anything else in the folder ships to every user and has to be justified during
# review, so it is reported rather than silently packed.
popup = manifest.get("action", {}).get("default_popup")
for relative in (popup, "popup.css", "popup.js", "scanner.js"):
    if not isinstance(relative, str) or not (source / relative).is_file():
        problems.append(f"required popup file {relative!r} does not exist")

allowed = {"manifest.json", "background.js", "picker.js", "picker.css", "popup.html", "popup.css", "popup.js", "scanner.js"}
unexpected = sorted(
    path.name
    for path in source.iterdir()
    if path.is_file() and path.name not in allowed and not path.name.startswith(".")
)

for problem in problems:
    print(f"  FAIL {problem}", file=sys.stderr)
for extra in unexpected:
    print(f"  note: unexpected file ships to users: {extra}", file=sys.stderr)

if problems:
    raise SystemExit(1)

print(f"  manifest_version 3, version {version}")
print(f"  identity pinned by key, {len(icons)} icons verified at their declared sizes")
PY

version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["version"])' "$MANIFEST")"
archive="$OUTPUT_DIRECTORY/ImageGallery-WebCollection-$version.zip"

if [[ "$verify_only" == "1" ]]; then
    echo "verified $SOURCE (nothing written)"
    exit 0
fi

mkdir -p "$OUTPUT_DIRECTORY"
rm -f "$archive"

# `-x` keeps Finder droppings out; `.` packs the folder's contents at the archive
# root, which is where the store requires manifest.json to be.
(cd "$SOURCE" && zip -r -X -q "$archive" . -x ".*" -x "*/.*")

size="$(du -h "$archive" | cut -f1)"
digest="$(shasum -a 256 "$archive" | cut -d' ' -f1)"

echo "wrote ${archive#"$ROOT"/} ($size)"
echo "sha256 $digest"
