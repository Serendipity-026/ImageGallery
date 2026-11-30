#!/bin/bash
# 公证发布前的本机只读预检。不读取、不打印、不保存任何凭据值。
# 用法: scripts/release-preflight.sh [--gate] [--profile NAME] [--repo owner/name]
set -uo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$REPO_ROOT" || exit 2

GATE=0
PROFILE=""
REPO_SLUG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --gate) GATE=1 ;;
    --profile) PROFILE="${2:-}"; shift ;;
    --repo) REPO_SLUG="${2:-}"; shift ;;
    -h|--help)
      echo "用法: $0 [--gate] [--profile NAME] [--repo owner/name]"
      exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
  shift
done

PASS=0; WARN=0; FAIL=0
pass() { printf "  [PASS] %s\n" "$1"; PASS=$((PASS+1)); }
warn() { printf "  [WARN] %s\n" "$1"; WARN=$((WARN+1)); }
fail() { printf "  [FAIL] %s\n" "$1"; FAIL=$((FAIL+1)); }
section() { printf "\n== %s ==\n" "$1"; }

section "平台与工具链"
if [ "$(uname -s)" = "Darwin" ]; then pass "macOS $(sw_vers -productVersion)"; else fail "需要 macOS"; fi
if command -v xcodebuild >/dev/null 2>&1; then pass "Xcode: $(xcodebuild -version | head -1)"; else fail "缺少 xcodebuild"; fi
if xcrun notarytool --version >/dev/null 2>&1; then pass "notarytool: $(xcrun notarytool --version | head -1)"; else fail "缺少 notarytool"; fi

section "签名证书"
IDENTITIES=$(security find-identity -v -p codesigning 2>/dev/null || true)
DEV_ID=$(printf "%s\n" "$IDENTITIES" | grep "Developer ID Application" | head -1 || true)
if [ -n "$DEV_ID" ]; then
  pass "找到 Developer ID Application"
  NAME=${DEV_ID#*\"}
  NAME=${NAME%\"}
  printf "         应设 APP_SIGNING_IDENTITY = %s\n" "$NAME"
  TEAM=${NAME##*\(}
  TEAM=${TEAM%\)*}
  if printf "%s" "$TEAM" | grep -Eq "^[A-Z0-9]{10}$"; then
    pass "可推导 APPLE_TEAM_ID = $TEAM"
  else
    warn "无法从证书名推导 10 位 Team ID，去 Membership 页确认"
  fi
else
  fail "没有 Developer ID Application 证书（Apple Development 不能公证）"
  printf "         下一步: 加入 Apple Developer Program, 在 portal 创建 Developer ID Application 证书\n"
fi

section "公证凭据"
if [ -n "$PROFILE" ]; then
  if xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1; then
    pass "notarytool 钥匙串 profile 可用: $PROFILE"
  else
    warn "profile 不可用或网络失败: $PROFILE"
  fi
else
  warn "未传 --profile（可选）。CI 用 APPLE_ID + app-specific password，本地试跑再 store-credentials"
fi

section "git 与发布触发"
if git remote get-url origin >/dev/null 2>&1; then
  ORIGIN=$(git remote get-url origin)
  pass "origin = $ORIGIN"
  if [ -z "$REPO_SLUG" ]; then
    REPO_SLUG=${ORIGIN#*github.com/}
    REPO_SLUG=${REPO_SLUG#*github.com:}
    REPO_SLUG=${REPO_SLUG%.git}
  fi
else
  fail "没有 origin 远端，CI 发布无法触发"
fi
if TAG=$(git describe --tags --exact-match HEAD 2>/dev/null); then pass "HEAD 已有 tag: $TAG"; else warn "HEAD 无 tag（正式发布时才需要）"; fi
if git rev-parse origin/master >/dev/null 2>&1; then
  AHEAD=$(git rev-list --count origin/master..HEAD 2>/dev/null || echo 0)
  if [ "$AHEAD" -gt 0 ]; then
    warn "$AHEAD 个提交未推送；CI 只构建远端代码"
  else
    pass "与 origin/master 无差异"
  fi
else
  warn "本地没有 origin/master 引用（fetch 后再判断）"
fi
DIRTY=$(git status --porcelain | wc -l | tr -d " ")
if [ "$DIRTY" -gt 0 ]; then warn "工作树有 $DIRTY 个未提交路径；发布应在收口候选提交上"; else pass "工作树干净"; fi

section "GitHub Secrets"
if command -v gh >/dev/null 2>&1; then
  if gh auth status >/dev/null 2>&1; then
    if [ -n "$REPO_SLUG" ]; then
      SECRETS=$(gh secret list --repo "$REPO_SLUG" 2>/dev/null || true)
      MISSING=""
      for n in APPLE_TEAM_ID APPLE_ID APPLE_ID_PASSWORD APPLE_CERT_P12_BASE64 APPLE_CERT_P12_PASSWORD APP_SIGNING_IDENTITY; do
        printf "%s\n" "$SECRETS" | awk "{print \$1}" | grep -qx "$n" || MISSING="$MISSING $n"
      done
      if [ -z "$MISSING" ]; then pass "6 个 Secrets 均已配置"; else warn "缺少 Secrets:$MISSING"; fi
    else
      warn "无法解析仓库 slug，传 --repo owner/name 以检查 Secrets"
    fi
  else
    warn "gh 已安装但未登录（先 gh auth login）"
  fi
else
  warn "gh 未安装；可网页配置 Secrets（brew install gh 可装）"
fi

if [ "$GATE" -eq 1 ]; then
  section "release-gate"
  if ruby scripts/release-gate.rb >/tmp/ig-release-gate.log 2>&1; then
    pass "release-gate 通过"
  else
    fail "release-gate 未通过，详见 /tmp/ig-release-gate.log"
  fi
fi

printf "\n== 汇总 ==\n  PASS %d / WARN %d / FAIL %d\n" "$PASS" "$WARN" "$FAIL"
if [ "$FAIL" -gt 0 ]; then
  printf "  结论: 还不能出公证包, 先处理 FAIL 项。\n"
  exit 1
fi
printf "  结论: 本机预检无阻塞项；正式发布前仍需门禁全绿并在收口提交上打 tag。\n"
exit 0
