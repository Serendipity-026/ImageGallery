#!/usr/bin/env bash
#
# 一键验收：把 TESTING.md 里的发布前矩阵串成一条命令，并给出可判定的结论。
#
#   scripts/run-acceptance.sh                 完整矩阵（静态门禁 + 扫描器自测 + 单元 + UI + Release + 发布门禁）
#   scripts/run-acceptance.sh --static-only   只跑静态门禁与扫描器自测，秒级
#   scripts/run-acceptance.sh --unit-only     静态 + 单元/集成测试（不含 UI 与 Release）
#   scripts/run-acceptance.sh --skip-ui       跳过 UI 测试（UI 测试需要可交互的图形会话）
#
# 常用选项：
#   --disable-swift-sandbox   给 swiftc 传 -disable-sandbox。仅在编译报宏插件
#                             （ObservationMacros 等）沙箱错误时需要，普通终端不要开。
#   --keep                    保留派生数据、结果包与日志，便于排查
#   --run-id <id>             指定本轮 ID（默认 accept-<时间戳>）
#   --report <path>           额外写一份 Markdown 结论
#   --stage-timeout <sec>     单个 stage 的超时，默认 3600
#
# 退出码：0 全绿；1 有 stage 失败；2 参数或环境问题。

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT" || exit 2

RUN_ID="accept-$(date +%Y%m%d-%H%M%S)"
WORK_DIR=""
REPORT=""
KEEP=0
STAGE_TIMEOUT=3600
SWIFT_SANDBOX_FLAGS=()
RUN_STATIC=1
RUN_UNIT=1
RUN_UI=1
RUN_RELEASE=1

usage() {
  sed -n '3,28p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --static-only) RUN_UNIT=0; RUN_UI=0; RUN_RELEASE=0 ;;
    --unit-only) RUN_UI=0; RUN_RELEASE=0 ;;
    --skip-static) RUN_STATIC=0 ;;
    --skip-ui) RUN_UI=0 ;;
    --skip-release) RUN_RELEASE=0 ;;
    --disable-swift-sandbox) SWIFT_SANDBOX_FLAGS=(OTHER_SWIFT_FLAGS=-disable-sandbox) ;;
    --keep) KEEP=1 ;;
    --run-id) RUN_ID="${2:?--run-id 需要值}"; shift ;;
    --report) REPORT="${2:?--report 需要路径}"; shift ;;
    --stage-timeout) STAGE_TIMEOUT="${2:?--stage-timeout 需要秒数}"; shift ;;
    -h|--help) usage ;;
    *) echo "未知参数: $1（--help 查看用法）" >&2; exit 2 ;;
  esac
  shift
done

WORK_DIR="${IG_WORK_DIR:-${TMPDIR:-/tmp}/ImageGallery-$RUN_ID}"
DERIVED_DATA="$WORK_DIR/DerivedData"
UNIT_BUNDLE="$WORK_DIR/Unit.xcresult"
UI_BUNDLE="$WORK_DIR/UI.xcresult"

mkdir -p "$WORK_DIR" || exit 2

# ---- stage 记账 -------------------------------------------------------------

STAGE_NAMES=()
STAGE_VERDICTS=()
STAGE_SECONDS=()
STAGE_NOTES=()

record() { # record <名称> <PASS|FAIL|SKIP> <秒> <备注>
  STAGE_NAMES+=("$1")
  STAGE_VERDICTS+=("$2")
  STAGE_SECONDS+=("$3")
  STAGE_NOTES+=("${4:-}")
}

timeout_prefix() {
  if command -v gtimeout >/dev/null 2>&1; then
    echo "gtimeout $STAGE_TIMEOUT"
  elif command -v timeout >/dev/null 2>&1; then
    echo "timeout $STAGE_TIMEOUT"
  else
    echo ""
  fi
}

run_stage() { # run_stage <名称> <命令...>
  local name="$1"; shift
  local slug log start code prefix
  slug="$(printf '%s' "$name" | tr ' /()' '_____')"
  log="$WORK_DIR/$slug.log"
  prefix="$(timeout_prefix)"

  printf '▶ %s … ' "$name"
  start=$SECONDS
  if [ -n "$prefix" ]; then
    # shellcheck disable=SC2086
    $prefix "$@" >"$log" 2>&1
  else
    "$@" >"$log" 2>&1
  fi
  code=$?
  local elapsed=$((SECONDS - start))

  if [ $code -eq 0 ]; then
    printf 'PASS (%ss)\n' "$elapsed"
    record "$name" PASS "$elapsed"
    TAIL_LINES+=("")
  else
    printf 'FAIL (%ss, exit %s)\n' "$elapsed" "$code"
    printf '  └ 日志: %s\n' "$log"
    tail -n 15 "$log" | sed 's/^/    /'
    record "$name" FAIL "$elapsed" "exit $code"
    TAIL_LINES+=("$log")
    FAILED=1
  fi
  return "$code"
}

TAIL_LINES=()
FAILED=0

run_test_stage() { # run_test_stage <名称> <-only-testing 目标> <结果包路径>
  local name="$1" only="$2" bundle="$3"
  local log="$WORK_DIR/$(printf '%s' "$name" | tr ' /()' '_____').log"
  local start elapsed summary summary_code exec_code

  printf '▶ %s … ' "$name"
  start=$SECONDS
  rm -rf "$bundle"
  xcodebuild test-without-building \
    -project ImageGallery.xcodeproj \
    -scheme ImageGallery \
    SWIFT_TREAT_WARNINGS_AS_ERRORS=YES -destination 'platform=macOS' \
    -parallel-testing-enabled NO \
    -derivedDataPath "$DERIVED_DATA" \
    -only-testing:"$only" \
    -resultBundlePath "$bundle" \
    ${SWIFT_SANDBOX_FLAGS[@]+"${SWIFT_SANDBOX_FLAGS[@]}"} \
    >"$log" 2>&1
  exec_code=$?
  elapsed=$((SECONDS - start))

  summary="$(python3 scripts/summarize-xcresult.py "$bundle" --label "$name" 2>&1)"
  summary_code=$?

  if [ $exec_code -eq 0 ] && [ $summary_code -eq 0 ]; then
    printf 'PASS (%ss)\n' "$elapsed"
    printf '%s\n' "$summary" | sed 's/^/  /'
    record "$name" PASS "$elapsed" "$(printf '%s' "$summary" | head -1 | sed 's/^[^:]*: *//')"
  else
    printf 'FAIL (%ss, xcodebuild=%s, 解析=%s)\n' "$elapsed" "$exec_code" "$summary_code"
    printf '%s\n' "$summary" | sed 's/^/  /'
    printf '  └ 日志: %s\n' "$log"
    if [ "$summary_code" -ne 0 ]; then
      tail -n 15 "$log" | sed 's/^/    /'
    fi
    record "$name" FAIL "$elapsed" "xcodebuild=$exec_code parse=$summary_code"
    FAILED=1
  fi
}

# ---- 环境预检 ---------------------------------------------------------------

printf '验收 ID: %s\n工作目录: %s\n\n' "$RUN_ID" "$WORK_DIR"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "找不到 xcodebuild，确认 Xcode 命令行工具已安装" >&2
  exit 2
fi

FREE_GB="$(df -g "$WORK_DIR" 2>/dev/null | awk 'NR==2 {print $4}')"
if [ -n "${FREE_GB:-}" ] && [ "$FREE_GB" -lt 8 ] 2>/dev/null; then
  echo "⚠️  可用空间仅 ${FREE_GB} GB。一轮 build-for-testing + 两个结果包约需 2-3 GB，"
  echo "    磁盘不足会让 xcodebuild 以不直观的方式失败。建议先跑 scripts/clean-build-caches.sh --apply。"
fi

# ---- stage 1: 静态门禁 ------------------------------------------------------

if [ "$RUN_STATIC" -eq 1 ]; then
  run_stage "规范: git diff --check" git diff --check
  run_stage "静态分析: run-static-analysis.py" python3 scripts/run-static-analysis.py
  run_stage "扫描器自测: scripts/tests" python3 -m unittest discover -s scripts/tests -p 'test_*.py'
fi

# ---- stage 2: 测试 ---------------------------------------------------------

if [ "$RUN_UNIT" -eq 1 ] || [ "$RUN_UI" -eq 1 ]; then
  run_stage "编译测试产物: build-for-testing" \
    xcodebuild build-for-testing \
      -project ImageGallery.xcodeproj \
      -scheme ImageGallery \
      SWIFT_TREAT_WARNINGS_AS_ERRORS=YES -destination 'platform=macOS' \
      -parallel-testing-enabled NO \
      -derivedDataPath "$DERIVED_DATA" \
      ${SWIFT_SANDBOX_FLAGS[@]+"${SWIFT_SANDBOX_FLAGS[@]}"}

  build_status=$?
  if [ "$RUN_UNIT" -eq 1 ]; then
    if [ "$build_status" -eq 0 ] && [ -d "$DERIVED_DATA/Build/Products" ]; then
      run_test_stage "单元/集成测试: ImageGalleryTests" ImageGalleryTests "$UNIT_BUNDLE"
    else
      printf '▶ 单元/集成测试: ImageGalleryTests … SKIP（测试产物没编出来）\n'
      record "单元/集成测试: ImageGalleryTests" SKIP 0 "build-for-testing 失败"
      FAILED=1
    fi
  fi

  if [ "$RUN_UI" -eq 1 ]; then
    if [ "$build_status" -eq 0 ] && [ -d "$DERIVED_DATA/Build/Products" ]; then
      run_test_stage "UI 测试: ImageGalleryUITests" ImageGalleryUITests "$UI_BUNDLE"
    else
      printf '▶ UI 测试: ImageGalleryUITests … SKIP（测试产物没编出来）\n'
      record "UI 测试: ImageGalleryUITests" SKIP 0 "build-for-testing 失败"
      FAILED=1
    fi
  fi
fi

# ---- stage 3: Release 与发布门禁 -------------------------------------------

if [ "$RUN_RELEASE" -eq 1 ]; then
  run_stage "Release 构建" \
    xcodebuild build \
      -project ImageGallery.xcodeproj \
      -scheme ImageGallery \
      -configuration Release \
      SWIFT_TREAT_WARNINGS_AS_ERRORS=YES -destination 'platform=macOS' \
      -derivedDataPath "$DERIVED_DATA-release" \
      ${SWIFT_SANDBOX_FLAGS[@]+"${SWIFT_SANDBOX_FLAGS[@]}"}
  run_stage "发布门禁: release-gate.rb" ruby scripts/release-gate.rb --skip-tests
fi

# ---- 结论 -------------------------------------------------------------------

printf '\n———— 验收结论 ————\n'
VERDICT="全绿"
for index in "${!STAGE_NAMES[@]}"; do
  printf '%-8s %-42s %6ss  %s\n' \
    "${STAGE_VERDICTS[$index]}" "${STAGE_NAMES[$index]}" "${STAGE_SECONDS[$index]}" "${STAGE_NOTES[$index]}"
  [ "${STAGE_VERDICTS[$index]}" != "PASS" ] && VERDICT="有失败"
done
printf '结果: %s（%s）\n' "$VERDICT" "$RUN_ID"

if [ -n "$REPORT" ]; then
  # --report 常被指到 docs/evidence/，该目录可能还不存在；先建出来，
  # 否则重定向失败会让"结论已写入"变成一句谎话。
  mkdir -p "$(dirname "$REPORT")" || { printf '无法创建报告目录: %s\n' "$(dirname "$REPORT")" >&2; exit 1; }
  {
    printf '# 验收结论 %s\n\n' "$RUN_ID"
    printf '| 结果 | Stage | 耗时 | 备注 |\n|---|---|---|---|\n'
    for index in "${!STAGE_NAMES[@]}"; do
      printf '| %s | %s | %ss | %s |\n' \
        "${STAGE_VERDICTS[$index]}" "${STAGE_NAMES[$index]}" \
        "${STAGE_SECONDS[$index]}" "${STAGE_NOTES[$index]}"
    done
    printf '\n总体：**%s**\n' "$VERDICT"
    [ -d "$UNIT_BUNDLE" ] && printf '\n- 单元结果包：`%s`\n' "$UNIT_BUNDLE"
    [ -d "$UI_BUNDLE" ] && printf -- '\n- UI 结果包：`%s`\n' "$UI_BUNDLE"
  } >"$REPORT"
  printf '结论已写入: %s\n' "$REPORT"
fi

if [ "$KEEP" -eq 1 ]; then
  printf '派生数据与日志保留在: %s\n' "$WORK_DIR"
else
  rm -rf "$DERIVED_DATA" "$DERIVED_DATA-release"
  printf '已清理派生数据；日志与结果包保留在: %s\n' "$WORK_DIR"
fi

[ "$FAILED" -eq 0 ] && exit 0
exit 1
