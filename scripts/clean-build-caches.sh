#!/usr/bin/env bash
#
# Reap derived-data directories left behind by per-run builds.
#
# Why this exists: the project rule is "one fresh -derivedDataPath per test or
# build run" (TESTING.md). That rule is correct — shared DerivedData makes
# failures impossible to attribute — but it leaks ~500 MB per run. One long
# session produced 15 GB before anyone noticed.
#
# Default is a dry run. Nothing is deleted without --apply.
#
# Usage:
#   scripts/clean-build-caches.sh                 # list what would go
#   scripts/clean-build-caches.sh --apply         # delete, keep newest 1
#   scripts/clean-build-caches.sh --apply --keep 2
#   scripts/clean-build-caches.sh --apply --include-inrepo
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KEEP=1
APPLY=0
INCLUDE_INREPO=0

while [ $# -gt 0 ]; do
    case "$1" in
        --apply) APPLY=1 ;;
        --keep) KEEP="${2:?--keep needs a count}"; shift ;;
        --include-inrepo) INCLUDE_INREPO=1 ;;
        -h|--help) sed -n '3,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

# A directory only counts if it actually looks like derived data. This guards
# against deleting a hand-made directory that merely matches the name pattern.
looks_like_derived_data() {
    [ -d "$1/Build" ] || [ -f "$1/info.plist" ] || [ -d "$1/Logs" ]
}

collect() {
    for dir in "$@"; do
        [ -d "$dir" ] || continue
        looks_like_derived_data "$dir" || continue
        printf '%s\t%s\n' "$(stat -f '%m' "$dir")" "$dir"
    done | sort -rn | awk -F'\t' -v keep="$KEEP" 'NR > keep { print $2 }'
}

TARGETS="$(collect /tmp/IG-DD-* /tmp/ImageGallery-DD-*)"

if [ "$INCLUDE_INREPO" = "1" ]; then
    TARGETS="$(printf '%s\n%s\n' "$TARGETS" \
        "$(collect "$REPO_ROOT"/build/DD* "$REPO_ROOT"/build/DerivedData)" | sed '/^$/d')"
fi

if [ -z "$TARGETS" ]; then
    echo "Nothing to reap. (keeping newest $KEEP)"
    exit 0
fi

total_kb=0
while IFS= read -r dir; do
    kb="$(du -sk "$dir" | cut -f1)"
    total_kb=$((total_kb + kb))
    printf '%6s MB  %s\n' "$((kb / 1024))" "$dir"
done <<< "$TARGETS"

printf '\n%d directories, %d MB total. Keeping newest %d.\n' \
    "$(printf '%s\n' "$TARGETS" | wc -l | tr -d ' ')" "$((total_kb / 1024))" "$KEEP"

if [ "$APPLY" = "0" ]; then
    echo "Dry run — re-run with --apply to delete."
    exit 0
fi

while IFS= read -r dir; do
    rm -rf "$dir"
done <<< "$TARGETS"

echo "Done. Free space now:"
df -h /System/Volumes/Data | tail -1
