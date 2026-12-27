#!/bin/bash
# Run from the repository root with a destination directory or --check.
set -euo pipefail
cd "$(dirname "$0")/../.."
host="$(dirname "$(xcrun --find swift)")/../lib/swift/host"
out="${1:?Provide an output directory or --check}"
baseline=docs/evidence/phase19/ds21/DS-10.4
if [[ "$out" == --check ]]; then
    out="$(mktemp -d)"
    trap 'rm -f "$out"/{sites,sources,symbols}.tsv; rmdir "$out"' EXIT
fi
mkdir -p "$out"
xcrun swift -swift-version 6 -I "$host" -L "$host" -Xlinker -rpath -Xlinker "$host" \
    scripts/scans/symbol-inventory.swift "$out"
if [[ "$1" == --check ]]; then
    diff -q "$baseline/sites.tsv" "$out/sites.tsv"
    diff -q "$baseline/sources.tsv" "$out/sources.tsv"
    # AppKit alignment sizes can differ by OS. Compare names, tokens and source counts.
    diff -u <(cut -f1,2,4 "$baseline/symbols.tsv") <(cut -f1,2,4 "$out/symbols.tsv")
fi
