# NP-805 发布候选记录

## 当前结论

NP-805 已完成本地可执行范围内的 Release archive、包结构、DMG、重新安装与隔离启动验证。正式 Developer ID 签名、Apple 公证与票据装订尚未执行，因为本机钥匙串没有可用签名身份，仓库环境也没有 Apple 公证凭据；因此当前候选不是可对外分发版本。

## 已验证

- Release archive：`/tmp/ImageGallery-NP805-Unsigned.xcarchive`
- Archive 结果：成功；版本 `1.0 (1)`；Bundle ID `com.iridescent.ImageGallery`
- 架构：universal `arm64 + x86_64`
- 临时安装副本：`/tmp/ImageGallery-NP805-Install/ImageGallery.app`
- 临时签名：ad-hoc + Hardened Runtime；严格 bundle signature 校验通过
- Entitlements：App Sandbox、app-scope bookmark、用户选择文件读写及既有 library-validation 配置均进入签名
- DMG：`/tmp/ImageGallery-NP805-RC.dmg`，校验和与挂载验证通过
- SHA-256：`c78e4abd1b9428d02b48a91b7874ae47542c0d5b11cc183af8081107b01a7ba7`
- 安装验证：从 DMG 重新复制后，严格签名结构校验通过
- 启动验证：Release 副本成功运行；数据写入应用容器内 NP-805 专用 `PerformanceRuns` UUID 目录，没有接触默认图库
- 发布门禁：release gate 8/8、static/i18n/Catalog、bug-scan、YAML parse 与 `git diff --check` 通过

## 本轮修正的发布链路

1. 不再从空的 project `DEVELOPMENT_TEAM` 提取 Team ID；CI 直接验证并使用 `APPLE_TEAM_ID` secret。
2. archive 前逐项验证全部 6 个发布 secrets，并检查 Team ID 格式。
3. 临时 keychain 使用每轮随机密码，并将密码传给 partition-list 配置。
4. archive 后增加 `codesign --verify --deep --strict`。
5. dry run 不再创建 GitHub Release。
6. release gate 与发布文档同步到新合同。

## 未完成的外部步骤

- `Developer ID Application` 正式签名：本机 `security find-identity` 返回 0 个可用身份。
- Apple notarization：缺少 Apple Developer Team、Apple ID app-specific password 与 Developer ID `.p12`。
- Staple/Gatekeeper 最终验证：当前 DMG 按预期没有 Apple ticket，不能作为公开发布包。

## 解除阻塞

在 GitHub Actions 配置 `APPLE_TEAM_ID`、`APPLE_ID`、`APPLE_ID_PASSWORD`、`APPLE_CERT_P12_BASE64`、`APPLE_CERT_P12_PASSWORD`、`APP_SIGNING_IDENTITY`，先执行 Release workflow 的 `dry_run`，通过后再以 `v1.0.0` tag 触发正式公证与 Release。
