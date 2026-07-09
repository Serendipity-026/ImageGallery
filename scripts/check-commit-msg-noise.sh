#!/bin/sh
# scripts/check-commit-msg-noise.sh
# 拦截 commit message 含噪声词 (修真 等), 阻止 commit
# 安装:
#   git config core.hooksPath scripts/hooks
# 已生效于本仓库
MSG_FILE="$1"
MSG=$(cat "$MSG_FILE")

NOISE_WORDS="修真"

for word in $NOISE_WORDS; do
    if echo "$MSG" | grep -q "$word"; then
        echo ""
        echo "❌ Blocked: commit message 含噪声词 '$word'"
        echo "   这是之前无意中用的 fill-noise, commit message 请删掉."
        echo "   例: '修真 V6.463 GridLayout' → 'V6.463 GridLayout 改为 fixed-column'"
        echo ""
        exit 1
    fi
done
exit 0
