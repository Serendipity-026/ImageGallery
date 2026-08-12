#!/bin/zsh
set -euo pipefail

usage() {
  echo "Usage: $0 <10000|50000>"
}

COUNT="${1:-}"
TRACE_LABEL="${PHASE7_TRACE_LABEL:-np702}"
if [[ "$COUNT" != "10000" && "$COUNT" != "50000" ]]; then
  usage
  exit 2
fi
case "$TRACE_LABEL" in
  ""|*[!a-z0-9-]*)
    echo "Invalid PHASE7_TRACE_LABEL: $TRACE_LABEL"
    exit 2
    ;;
esac

PROJECT_ROOT="${0:A:h:h}"
source "${0:A:h}/phase7-runtime.sh"
phase7_prepare_artifacts_directory
DERIVED_DATA="$PHASE7_ARTIFACTS_DIR/DerivedData"
APP="$DERIVED_DATA/Build/Products/Release/ImageGallery.app"
BINARY="$APP/Contents/MacOS/ImageGallery"
BUNDLE_ID="com.iridescent.ImageGallery"
BASE="$HOME/Library/Containers/$BUNDLE_ID/Data/Library/Application Support/ImageGallery/PerformanceRuns"
if [[ "$COUNT" == "10000" ]]; then
  RUN_ID="70100000-0000-4000-8000-000000010000"
else
  RUN_ID="70100000-0000-4000-8000-000000050000"
fi
ROOT="$BASE/$RUN_ID"
SUITE="$BUNDLE_ID.Performance.np701.$COUNT.seed701"
METRICS="$ROOT/Metrics/$TRACE_LABEL-$COUNT-memory.json"
TRACE_DIR="$PHASE7_ARTIFACTS_DIR/Traces"
TRACE="$TRACE_DIR/$TRACE_LABEL-$COUNT-activity-monitor.trace"
TOC="$TRACE_DIR/$TRACE_LABEL-$COUNT-activity-monitor-toc.xml"
RSS_CSV="$TRACE_DIR/$TRACE_LABEL-$COUNT-rss-kib.csv"
LOG="$PHASE7_ARTIFACTS_DIR/Logs/$COUNT-memory.log"

if [[ ! -f "$ROOT/verification.json" ]]; then
  echo "Verified Phase 7 fixture not found: $ROOT"
  exit 3
fi

cd "$PROJECT_ROOT"
if [[ "${PHASE7_SKIP_BUILD:-0}" != "1" ]]; then
  xcodebuild build -quiet \
    -project ImageGallery.xcodeproj \
    -scheme ImageGallery \
    -configuration Release \
    -destination 'platform=macOS' \
    -derivedDataPath "$DERIVED_DATA"
fi

mkdir -p "$TRACE_DIR" "${LOG:h}"
rm -rf "$TRACE"
rm -f "$TOC" "$RSS_CSV"
rm -f "$METRICS"

env -i \
  HOME="$HOME" \
  USER="$USER" \
  LOGNAME="$USER" \
  PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
  TMPDIR="$PHASE7_ARTIFACTS_DIR" \
  LANG="en_US.UTF-8" \
  IMAGEGALLERY_PERFORMANCE_FIXTURE=1 \
  "$BINARY" \
  -ApplePersistenceIgnoreState YES \
  -performance-storage-root "$ROOT" \
  -performance-defaults-suite "$SUITE" \
  -performance-metrics-file "$METRICS" \
  >"$LOG" 2>&1 &
APP_PID=$!
TRACE_PID=""
RSS_PID=""

cleanup() {
  if [[ -n "$RSS_PID" ]] && kill -0 "$RSS_PID" 2>/dev/null; then
    kill "$RSS_PID" 2>/dev/null || true
  fi
  if [[ -n "$TRACE_PID" ]] && kill -0 "$TRACE_PID" 2>/dev/null; then
    kill "$TRACE_PID" 2>/dev/null || true
  fi
  if [[ -n "$APP_PID" ]] && kill -0 "$APP_PID" 2>/dev/null; then
    kill "$APP_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

for _ in {1..300}; do
  kill -0 "$APP_PID" 2>/dev/null || {
    echo "ImageGallery exited before profiling"
    exit 4
  }
  WINDOW_COUNT="$(osascript -e 'tell application "System Events" to count windows of process "ImageGallery"' 2>/dev/null || echo 0)"
  [[ "$WINDOW_COUNT" -gt 0 ]] && break
  sleep 0.1
done
if [[ "$COUNT" == "50000" ]]; then
  sleep 25
else
  sleep 8
fi

echo "elapsed_ms,rss_kib" > "$RSS_CSV"
(
  START_NS="$(python3 -c 'import time; print(time.monotonic_ns())')"
  while kill -0 "$APP_PID" 2>/dev/null; do
    NOW_NS="$(python3 -c 'import time; print(time.monotonic_ns())')"
    RSS="$(ps -o rss= -p "$APP_PID" | tr -d ' ')"
    [[ -n "$RSS" ]] && echo "$(((NOW_NS - START_NS) / 1000000)),$RSS" >> "$RSS_CSV"
    sleep 0.25
  done
) &
RSS_PID=$!

env -i \
  HOME="$HOME" \
  USER="$USER" \
  LOGNAME="$USER" \
  PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
  TMPDIR="$PHASE7_ARTIFACTS_DIR" \
  LANG="en_US.UTF-8" \
  xcrun xctrace record --quiet --no-prompt \
  --template 'Activity Monitor' \
  --time-limit 20s \
  --output "$TRACE" \
  --attach "$APP_PID" &
TRACE_PID=$!
sleep 3

osascript "$PROJECT_ROOT/scripts/phase7-interaction.applescript" scroll

set +e
wait "$TRACE_PID"
TRACE_STATUS=$?
set -e
TRACE_PID=""
if [[ "$TRACE_STATUS" != "0" && "$TRACE_STATUS" != "2" && "$TRACE_STATUS" != "54" ]]; then
  echo "xctrace failed with status $TRACE_STATUS"
  exit "$TRACE_STATUS"
fi

osascript -e 'tell application "ImageGallery" to quit' >/dev/null 2>&1 || true
for _ in {1..100}; do
  kill -0 "$APP_PID" 2>/dev/null || break
  sleep 0.1
done
if [[ ! -f "$METRICS" ]]; then
  echo "Aggregate performance metrics were not flushed: $METRICS"
  exit 7
fi
phase7_require_regular_file "$METRICS"
phase7_require_regular_file "$RSS_CSV"

xcrun xctrace export --input "$TRACE" --toc --output "$TOC"
phase7_require_regular_file "$TOC"
if ! rg -q 'schema="activity-monitor' "$TOC"; then
  echo "Trace is missing an Activity Monitor table: $TRACE"
  exit 5
fi
if ! rg -q '/Build/Products/Release/ImageGallery\.app/Contents/MacOS/ImageGallery' "$TOC"; then
  echo "Trace did not attach to the expected Release binary: $TRACE"
  exit 6
fi

echo "Recorded Phase 7 Activity Monitor trace: $TRACE"
echo "Recorded resident-memory samples: $RSS_CSV"
echo "Recorded aggregate metrics: $METRICS"
phase7_print_artifacts_directory
