#!/bin/zsh
set -euo pipefail

usage() {
  echo "Usage: $0 <10000|50000> <scroll|resize|filter|viewer|thumbnail-cold>"
}

COUNT="${1:-}"
SCENARIO="${2:-}"
TRACE_LABEL="${PHASE7_TRACE_LABEL:-np702}"
if [[ "$COUNT" != "10000" && "$COUNT" != "50000" ]]; then
  usage
  exit 2
fi
case "$SCENARIO" in
  scroll|resize|filter|viewer|thumbnail-cold) ;;
  *) usage; exit 2 ;;
esac
case "$TRACE_LABEL" in
  ""|*[!a-z0-9-]*)
    echo "Invalid PHASE7_TRACE_LABEL: $TRACE_LABEL"
    exit 2
    ;;
esac

PROJECT_ROOT="${0:A:h:h}"
DERIVED_DATA="/private/tmp/ImageGallery-Phase7-Release"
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
METRICS="$ROOT/Metrics/$TRACE_LABEL-$COUNT-$SCENARIO.json"
TRACE_DIR="/private/tmp/ImageGallery-Phase7-Traces"
TRACE="$TRACE_DIR/$TRACE_LABEL-$COUNT-$SCENARIO.trace"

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

mkdir -p "$TRACE_DIR"
rm -rf "$TRACE"
rm -f "$METRICS"
if [[ "$SCENARIO" == "thumbnail-cold" ]]; then
  rm -rf "$ROOT/Caches/Thumbnails/v1"
fi

env -i \
  HOME="$HOME" \
  USER="$USER" \
  LOGNAME="$USER" \
  PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
  TMPDIR="${TMPDIR:-/private/tmp}" \
  LANG="en_US.UTF-8" \
  IMAGEGALLERY_PERFORMANCE_FIXTURE=1 \
  "$BINARY" \
  -ApplePersistenceIgnoreState YES \
  -performance-storage-root "$ROOT" \
  -performance-defaults-suite "$SUITE" \
  -performance-metrics-file "$METRICS" \
  >"/private/tmp/ImageGallery-Phase7-$COUNT-$SCENARIO.log" 2>&1 &
APP_PID=$!
TRACE_PID=""
NOTIFY_PID=""

cleanup() {
  if [[ -n "$TRACE_PID" ]] && kill -0 "$TRACE_PID" 2>/dev/null; then
    kill "$TRACE_PID" 2>/dev/null || true
  fi
  if [[ -n "$NOTIFY_PID" ]] && kill -0 "$NOTIFY_PID" 2>/dev/null; then
    kill "$NOTIFY_PID" 2>/dev/null || true
  fi
  if kill -0 "$APP_PID" 2>/dev/null; then
    kill "$APP_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

for _ in {1..80}; do
  kill -0 "$APP_PID" 2>/dev/null || {
    echo "ImageGallery exited before profiling"
    exit 4
  }
  WINDOW_COUNT="$(osascript -e 'tell application "System Events" to count windows of process "ImageGallery"' 2>/dev/null || echo 0)"
  [[ "$WINDOW_COUNT" -gt 0 ]] && break
  sleep 0.1
done
if [[ "$COUNT" == "50000" ]]; then
  # The 50k production startup paths include recovery, full query materialization,
  # metadata snapshot construction and external-file availability scanning.
  # Keep those in the dedicated launch trace, not in a steady-state interaction.
  sleep 25
else
  sleep 8
fi

TRACE_NOTIFICATION="com.iridescent.ImageGallery.phase7.$APP_PID.$TRACE_LABEL.$SCENARIO"
/usr/bin/notifyutil -w "$TRACE_NOTIFICATION" >/dev/null &
NOTIFY_PID=$!
xcrun xctrace record --quiet --no-prompt \
  --template 'Time Profiler' \
  --time-limit 20s \
  --output "$TRACE" \
  --notify-tracing-started "$TRACE_NOTIFICATION" \
  --attach "$APP_PID" &
TRACE_PID=$!
for _ in {1..300}; do
  kill -0 "$NOTIFY_PID" 2>/dev/null || break
  kill -0 "$TRACE_PID" 2>/dev/null || {
    echo "xctrace exited before reporting tracing started"
    exit 8
  }
  sleep 0.1
done
if kill -0 "$NOTIFY_PID" 2>/dev/null; then
  echo "Timed out waiting for xctrace tracing-started notification"
  exit 8
fi
wait "$NOTIFY_PID"
NOTIFY_PID=""
sleep 1

if [[ "$SCENARIO" == "thumbnail-cold" ]]; then
  osascript "$PROJECT_ROOT/scripts/phase7-interaction.applescript" scroll
else
  osascript "$PROJECT_ROOT/scripts/phase7-interaction.applescript" "$SCENARIO"
fi

set +e
wait "$TRACE_PID"
TRACE_STATUS=$?
set -e
TRACE_PID=""
if [[ "$TRACE_STATUS" != "0" && "$TRACE_STATUS" != "2" && "$TRACE_STATUS" != "54" ]]; then
  echo "xctrace failed with status $TRACE_STATUS"
  exit "$TRACE_STATUS"
fi
if [[ "$TRACE_STATUS" == "2" ]]; then
  echo "xctrace completed with the known local unified-log-store warning; validating exported Time Profiler tables."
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
mkdir -p "/private/tmp/ImageGallery-Phase7-Summaries"
cp "$METRICS" "/private/tmp/ImageGallery-Phase7-Summaries/$TRACE_LABEL-$COUNT-$SCENARIO-metrics.json"

TOC="$TRACE_DIR/$TRACE_LABEL-$COUNT-$SCENARIO-toc.xml"
set +e
xcrun xctrace export --input "$TRACE" --toc --output "$TOC"
EXPORT_STATUS=$?
set -e
if [[ "$EXPORT_STATUS" != "0" || ! -s "$TOC" ]]; then
  rm -f "$TOC"
  sleep 1
  xcrun xctrace export --input "$TRACE" --toc --output "$TOC"
fi
if ! rg -q 'schema="time-sample"' "$TOC"; then
  echo "Trace is missing the Time Profiler sample table: $TRACE"
  exit 5
fi
if ! rg -q '/Build/Products/Release/ImageGallery\.app/Contents/MacOS/ImageGallery' "$TOC"; then
  echo "Trace did not attach to the expected Release binary: $TRACE"
  exit 6
fi
echo "Recorded Phase 7 interaction trace: $TRACE"
echo "Recorded aggregate metrics: $METRICS"
