#!/bin/zsh
set -euo pipefail

usage() {
  echo "Usage: $0 <label> <10000|50000> <scenario>"
}

LABEL="${1:-}"
COUNT="${2:-}"
SCENARIO="${3:-}"
case "$LABEL" in
  ""|*[!a-z0-9-]*) usage; exit 2 ;;
esac
if [[ "$COUNT" != "10000" && "$COUNT" != "50000" ]] || [[ -z "$SCENARIO" ]]; then
  usage
  exit 2
fi

PROJECT_ROOT="${0:A:h:h}"
if [[ -z "${PHASE7_ARTIFACTS_DIR:-}" ]]; then
  echo "Set PHASE7_ARTIFACTS_DIR to the private directory printed by the recording command."
  exit 2
fi
source "${0:A:h}/phase7-runtime.sh"
phase7_prepare_artifacts_directory
TRACE="$PHASE7_ARTIFACTS_DIR/Traces/$LABEL-$COUNT-$SCENARIO.trace"
SUMMARY_DIR="$PHASE7_ARTIFACTS_DIR/Summaries"
XML="$SUMMARY_DIR/$LABEL-$COUNT-$SCENARIO-time-profile.xml"
JSON="$SUMMARY_DIR/$LABEL-$COUNT-$SCENARIO.json"
if [[ ! -d "$TRACE" ]]; then
  echo "Trace not found: $TRACE"
  exit 3
fi

mkdir -p "$SUMMARY_DIR"
rm -f "$XML" "$JSON"
set +e
xcrun xctrace export \
  --input "$TRACE" \
  --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' \
  --output "$XML"
EXPORT_STATUS=$?
set -e
if [[ "$EXPORT_STATUS" != "0" || ! -s "$XML" ]]; then
  rm -f "$XML"
  sleep 1
  xcrun xctrace export \
    --input "$TRACE" \
    --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' \
    --output "$XML"
fi
phase7_require_regular_file "$XML"

python3 "$PROJECT_ROOT/scripts/summarize-phase7-trace.py" \
  "$XML" \
  --photo-count "$COUNT" \
  --scenario "$SCENARIO" \
  --output "$JSON"
echo "Wrote Phase 7 trace summary: $JSON"
phase7_print_artifacts_directory
