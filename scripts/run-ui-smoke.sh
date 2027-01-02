#!/usr/bin/env bash
#
# 核心 UI 冒烟子集：在可交互的图形会话里快速验证主链路，不替代全量 UI 矩阵。
#
#   scripts/run-ui-smoke.sh            构建一次并运行全部冒烟用例
#   scripts/run-ui-smoke.sh --suite    在完整 ImageGalleryUITests 目标上运行全部 UI 用例
#   scripts/run-ui-smoke.sh --keep     保留派生数据与结果包
#   scripts/run-ui-smoke.sh --list     只打印冒烟用例清单
#
# 覆盖：选择与删除、回收站删除确认/恢复、导入、查看器进入/退出、项目概览、色标。
# 这些用例在 TESTING.md 的发布前矩阵内，也适合作为夜间/发布前的固定子集。
# `--suite` 跳过用例筛选，耗时明显更长，用于发布候选或夜间的完整 UI 回归。

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT" || exit 2

SMOKE_TESTS=(
  "ImageGalleryUITests/SelectionAndDeleteTest/test_selectAndDeletePhoto"
  "ImageGalleryUITests/RecycleBinTest/test_deleteConfirmationEscapeKeepsPhoto"
  "ImageGalleryUITests/RecycleBinTest/test_recycleBinRestore_viaSidebar"
  "ImageGalleryUITests/ImportTest/test_importPhotoViaLaunchArg"
  "ImageGalleryUITests/ImmersiveViewTest/test_dismissViewerWithEscape"
  "ImageGalleryUITests/ImmersiveViewTest/test_viewerReplacesLibraryToolbar"
  "ImageGalleryUITests/FolderTest/test_projectOverviewUsesSidebarSearchAndSharedToolbar"
  "ImageGalleryUITests/PhotoColorLabelUITest/testColorLabelCanBeSetAndCleared"
)

KEEP=0
SUITE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --keep) KEEP=1 ;;
    --suite) SUITE=1 ;;
    --list)
      printf '%s\n' "${SMOKE_TESTS[@]}"
      exit 0
      ;;
    -h|--help)
      sed -n '3,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
  shift
done

if [ "$SUITE" -eq 1 ]; then
  RUN_ID="${IG_RUN_ID:-ui-suite-$(date +%Y%m%d-%H%M%S)}"
else
  RUN_ID="${IG_RUN_ID:-ui-smoke-$(date +%Y%m%d-%H%M%S)}"
fi
WORK_DIR="${IG_WORK_DIR:-${TMPDIR:-/tmp}/ImageGallery-$RUN_ID}"
DERIVED_DATA="$WORK_DIR/DerivedData"
if [ "$SUITE" -eq 1 ]; then
  RESULT_BUNDLE="$WORK_DIR/Suite.xcresult"
  LOG="$WORK_DIR/ui-suite.log"
else
  RESULT_BUNDLE="$WORK_DIR/Smoke.xcresult"
  LOG="$WORK_DIR/ui-smoke.log"
fi
mkdir -p "$WORK_DIR" || exit 2

ONLY_FLAGS=()
if [ "$SUITE" -eq 0 ]; then
  for test_id in "${SMOKE_TESTS[@]}"; do
    ONLY_FLAGS+=("-only-testing:$test_id")
  done
fi

echo "▶ build-for-testing …"
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
  build-for-testing >"$LOG" 2>&1 || {
  echo "FAIL: build-for-testing 失败，日志: ${LOG}"
  tail -n 20 "$LOG"
  exit 1
}

# Brace every variable that is followed by CJK punctuation: macOS /bin/bash 3.2
# pulls the multibyte characters into the variable name under a UTF-8 locale
# and aborts with "status?: unbound variable" when `set -u` is active.
if [ "$SUITE" -eq 1 ]; then
  echo "▶ UI suite (ImageGalleryUITests 全量) …"
else
  echo "▶ UI smoke (${#SMOKE_TESTS[@]} 个用例) …"
fi
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -derivedDataPath "$DERIVED_DATA" \
  -resultBundlePath "$RESULT_BUNDLE" \
  test-without-building \
  ${ONLY_FLAGS[@]+"${ONLY_FLAGS[@]}"} >>"$LOG" 2>&1
status=$?

if [ "$SUITE" -eq 1 ]; then
  if [ "$status" -eq 0 ]; then
    echo "PASS: UI suite 通过（结果包: ${RESULT_BUNDLE}）"
  else
    echo "FAIL: UI suite 失败（exit ${status}，日志: ${LOG}，结果包: ${RESULT_BUNDLE}）"
    tail -n 20 "$LOG"
  fi
elif [ "$status" -eq 0 ]; then
  echo "PASS: UI smoke 通过（结果包: ${RESULT_BUNDLE}）"
else
  echo "FAIL: UI smoke 失败（exit ${status}，日志: ${LOG}，结果包: ${RESULT_BUNDLE}）"
  tail -n 20 "$LOG"
fi

if [ "$KEEP" -eq 0 ] && [ "$status" -eq 0 ]; then
  rm -rf "$WORK_DIR"
fi
exit "$status"
