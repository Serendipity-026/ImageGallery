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
TRACE="/private/tmp/ImageGallery-Phase7-Traces/$LABEL-$COUNT-$SCENARIO.trace"
SUMMARY_DIR="/private/tmp/ImageGallery-Phase7-Summaries"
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

python3 "$PROJECT_ROOT/scripts/summarize-phase7-trace.py" \
  "$XML" \
  --photo-count "$COUNT" \
  --scenario "$SCENARIO" \
  --output "$JSON"
echo "Wrote Phase 7 trace summary: $JSON"
