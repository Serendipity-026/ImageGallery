#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d "${TMPDIR:-/tmp}/ImageGalleryAI.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/AIProbe.app"
bin="$app/Contents/MacOS/AIProbe"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp ImageGalleryUITests/Resources/test-fixtures/apollo.jpg "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.imagegallery.probe.ai00</string>
<key>CFBundleExecutable</key><string>AIProbe</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
</dict></plist>
PLIST
swiftc -parse-as-library -O -target "$(uname -m)-apple-macosx15.5" scripts/ai/probe.swift -o "$bin"
codesign --force --sign - --entitlements ImageGallery/ImageGallery.entitlements "$app"
codesign --verify --strict "$app"
"$bin" "$@"
