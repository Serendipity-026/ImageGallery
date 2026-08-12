#!/bin/zsh
set -euo pipefail

usage() {
  echo "Usage: $0 <10000|50000>"
}

COUNT="${1:-}"
if [[ "$COUNT" != "10000" && "$COUNT" != "50000" ]]; then
  usage
  exit 2
fi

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
TRACE_DIR="$PHASE7_ARTIFACTS_DIR/Traces"
TRACE="$TRACE_DIR/np702-$COUNT-app-launch.trace"
TOC="$TRACE_DIR/np702-$COUNT-app-launch-toc.xml"
LOG="$PHASE7_ARTIFACTS_DIR/Logs/$COUNT-launch.log"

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
rm -f "$TOC"

set +e
env -i \
  HOME="$HOME" \
  USER="$USER" \
  LOGNAME="$USER" \
  PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
  TMPDIR="$PHASE7_ARTIFACTS_DIR" \
  LANG="en_US.UTF-8" \
  xcrun xctrace record --quiet --no-prompt \
  --template 'App Launch' \
  --time-limit 20s \
  --output "$TRACE" \
  --env IMAGEGALLERY_PERFORMANCE_FIXTURE=1 \
  --target-stdout "$LOG" \
  --launch -- "$BINARY" \
  -ApplePersistenceIgnoreState YES \
  -performance-storage-root "$ROOT" \
  -performance-defaults-suite "$SUITE"
TRACE_STATUS=$?
set -e
if [[ "$TRACE_STATUS" != "0" && "$TRACE_STATUS" != "2" && "$TRACE_STATUS" != "54" ]]; then
  echo "xctrace failed with status $TRACE_STATUS"
  exit "$TRACE_STATUS"
fi

xcrun xctrace export --input "$TRACE" --toc --output "$TOC"
phase7_require_regular_file "$TOC"
if ! rg -q 'schema="life-cycle-period"' "$TOC"; then
  echo "Trace is missing the App Launch lifecycle table: $TRACE"
  exit 5
fi
if ! rg -Fq -- "-performance-storage-root $ROOT" "$TOC"; then
  echo "Trace target arguments do not contain the expected fixture root: $TRACE"
  exit 6
fi
echo "Recorded Phase 7 launch trace: $TRACE"
phase7_print_artifacts_directory
