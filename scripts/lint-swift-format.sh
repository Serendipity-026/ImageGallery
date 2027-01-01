#!/usr/bin/env bash
# Read-only swift-format lint for changed Swift files (or explicit paths).
#
# This optional gate never rewrites sources. It compliments the repository's
# own gates (run-static-analysis.py, bug-scan.py) by surfacing whitespace and
# structure drift on the files you touched. Run with `--all` for the full tree
# or pass file paths explicitly.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! xcrun --find swift-format >/dev/null 2>&1; then
  echo "swift-format not found; install the Xcode 26 toolchain" >&2
  exit 2
fi

files=()
if [ "$#" -gt 0 ]; then
  for arg in "$@"; do
    if [ "$arg" = "--all" ]; then
      while IFS= read -r path; do
        files+=("$path")
      done < <(find ImageGallery ImageGalleryTests ImageGalleryUITests Shared NativeHost -name '*.swift' 2>/dev/null | sort)
    else
      files+=("$arg")
    fi
  done
else
  while IFS= read -r path; do
    if [ -f "$path" ]; then
      files+=("$path")
    fi
  done < <(git diff --name-only HEAD -- '*.swift'; git ls-files --others --exclude-standard -- '*.swift')
fi

if [ "${#files[@]}" -eq 0 ]; then
  echo "No Swift files to lint."
  exit 0
fi

echo "Linting ${#files[@]} Swift file(s) in read-only mode..."
xcrun swift-format lint --strict --configuration .swift-format "${files[@]}"
