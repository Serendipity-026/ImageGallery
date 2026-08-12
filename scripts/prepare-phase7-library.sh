#!/bin/zsh
set -euo pipefail

usage() {
  echo "Usage: $0 <10000|50000> [seed]"
}

COUNT="${1:-}"
SEED="${2:-701}"
if [[ "$COUNT" != "10000" && "$COUNT" != "50000" ]]; then
  usage
  exit 2
fi
if ! [[ "$SEED" =~ '^[0-9]+$' ]]; then
  usage
  exit 2
fi

PROJECT_ROOT="${0:A:h:h}"
source "${0:A:h}/phase7-runtime.sh"
phase7_prepare_artifacts_directory
DERIVED_DATA="$PHASE7_ARTIFACTS_DIR/DerivedData"
BUNDLE_ID="com.iridescent.ImageGallery"
BASE="$HOME/Library/Containers/$BUNDLE_ID/Data/Library/Application Support/ImageGallery/PerformanceRuns"
if [[ "$COUNT" == "10000" ]]; then
  RUN_ID="70100000-0000-4000-8000-000000010000"
else
  RUN_ID="70100000-0000-4000-8000-000000050000"
fi
ROOT="$BASE/$RUN_ID"
SUITE="$BUNDLE_ID.Performance.np701.$COUNT.seed$SEED"

case "$ROOT" in
  "$BASE"/*) ;;
  *)
    echo "Refusing to prepare an unexpected performance root: $ROOT"
    exit 3
    ;;
esac

cd "$PROJECT_ROOT"
xcodebuild build -quiet \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA"

APP="$DERIVED_DATA/Build/Products/Release/ImageGallery.app"
BINARY="$APP/Contents/MacOS/ImageGallery"
if [[ ! -x "$BINARY" ]]; then
  echo "Release executable not found: $BINARY"
  exit 4
fi

rm -rf "$ROOT"
mkdir -p "$ROOT"

IMAGEGALLERY_PERFORMANCE_FIXTURE=1 "$BINARY" \
  -ApplePersistenceIgnoreState YES \
  -performance-storage-root "$ROOT" \
  -performance-defaults-suite "$SUITE" \
  -performance-fixture-action prepare \
  -performance-fixture-count "$COUNT" \
  -performance-fixture-seed "$SEED"

MANIFEST="$ROOT/manifest.json"
if [[ ! -f "$MANIFEST" ]]; then
  echo "Performance manifest was not produced: $MANIFEST"
  exit 5
fi

IMAGEGALLERY_PERFORMANCE_FIXTURE=1 "$BINARY" \
  -ApplePersistenceIgnoreState YES \
  -performance-storage-root "$ROOT" \
  -performance-defaults-suite "$SUITE" \
  -performance-fixture-action verify \
  -performance-fixture-count "$COUNT" \
  -performance-fixture-seed "$SEED"

VERIFICATION="$ROOT/verification.json"
if [[ ! -f "$VERIFICATION" ]]; then
  echo "Performance verification was not produced: $VERIFICATION"
  exit 6
fi

python3 -m json.tool "$MANIFEST"
python3 -m json.tool "$VERIFICATION"
echo "Prepared Phase 7 library: $ROOT"
phase7_print_artifacts_directory
