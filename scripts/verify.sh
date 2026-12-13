#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  quick) set -- --static-only ;;
  standard) set -- --unit-only ;;
  full) set -- ;;
  *) echo "Usage: scripts/verify.sh quick|standard|full" >&2; exit 2 ;;
esac
for test in scripts/tests/*.mjs; do
  node "$test"
done
exec scripts/run-acceptance.sh "$@"
