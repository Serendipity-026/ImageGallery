#!/usr/bin/env bash
# Read-only swift-format lint for changed Swift files (or explicit paths).
#
# This gate never rewrites sources. It complements the repository's own gates
# (run-static-analysis.py, bug-scan.py) by surfacing whitespace and structure
# drift on the files you touched. CI runs the --changed-since mode on every
# push and pull request so changed files must be clean, without requiring the
# legacy tree to be reformatted at once.
#
# Usage:
#   scripts/lint-swift-format.sh                     # changed vs HEAD + untracked
#   scripts/lint-swift-format.sh --changed-since REF # changed between REF and HEAD
#   scripts/lint-swift-format.sh --head-commit       # files changed by HEAD
#   scripts/lint-swift-format.sh --all               # every Swift file in the tree
#   scripts/lint-swift-format.sh FILE...             # explicit files
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! xcrun --find swift-format >/dev/null 2>&1; then
  echo "swift-format not found; install the Xcode 26 toolchain" >&2
  exit 2
fi

MODE="worktree"
REF=""
explicit=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --all) MODE="all" ;;
    --changed-since)
      if [ "$#" -lt 2 ]; then
        echo "--changed-since needs a git ref" >&2
        exit 2
      fi
      MODE="since"
      REF="$2"
      shift
      ;;
    --head-commit) MODE="head" ;;
    -h|--help)
      sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --*)
      echo "unknown option: $1" >&2
      exit 2
      ;;
    *) explicit+=("$1") ;;
  esac
  shift
done

files=()
if [ "${#explicit[@]}" -gt 0 ]; then
  files=("${explicit[@]}")
else
  case "$MODE" in
    all)
      while IFS= read -r path; do
        files+=("$path")
      done < <(find ImageGallery ImageGalleryTests ImageGalleryUITests Shared NativeHost -name '*.swift' 2>/dev/null | sort)
      ;;
    since)
      if ! git rev-parse --verify --quiet "${REF}^{commit}" >/dev/null; then
        echo "base ref not found: $REF" >&2
        exit 2
      fi
      # Compare the two trees directly instead of using a three-dot diff: CI
      # checks out with a shallow history, where three-dot diffs fail with
      # "no merge base" and would otherwise masquerade as "no files".
      if ! changed="$(git diff --name-only --diff-filter=ACMR "$REF" HEAD -- '*.swift')"; then
        echo "cannot diff $REF against HEAD" >&2
        exit 2
      fi
      while IFS= read -r path; do
        if [ -n "$path" ] && [ -f "$path" ]; then
          files+=("$path")
        fi
      done <<< "$changed"
      ;;
    head)
      # A shallow checkout exposes HEAD as a root commit, so diff-tree would
      # list the whole tree. Only lint when the parent commit is available.
      if ! git rev-parse --verify --quiet HEAD^ >/dev/null; then
        echo "HEAD has no parent in this clone (shallow checkout?); skipping incremental lint." >&2
        exit 0
      fi
      while IFS= read -r path; do
        if [ -f "$path" ]; then
          files+=("$path")
        fi
      done < <(git diff-tree --no-commit-id --name-only -r HEAD -- '*.swift')
      ;;
    *)
      while IFS= read -r path; do
        if [ -f "$path" ]; then
          files+=("$path")
        fi
      done < <(git diff --name-only HEAD -- '*.swift'; git ls-files --others --exclude-standard -- '*.swift')
      ;;
  esac
fi

if [ "${#files[@]}" -eq 0 ]; then
  echo "No Swift files to lint."
  exit 0
fi

echo "Linting ${#files[@]} Swift file(s) in read-only mode..."
xcrun swift-format lint --strict --configuration .swift-format "${files[@]}"
