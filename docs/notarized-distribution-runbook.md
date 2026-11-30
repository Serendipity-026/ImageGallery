# 公证 + 自建分发 Runbook

> 决策：走 Developer ID 签名 + Apple 公证 + 自建 DMG 分发（GitHub Releases），不上架 Mac App Store（2026-11-30 定）。
> 关联：[v1.0 Release Checklist](v1.0-release-checklist.md)、[改造收口清单](audit/MULTIMEDIA-REFACTOR-CLOSURE-CHECKLIST-2026-11-30.md)、[release.yml](../.github/workflows/release.yml)、[预检脚本](../scripts/release-preflight.sh)。

## 0. 现状（2026-11-30 实测）

| 项 | 状态 |
|---|---|
| 本机签名身份 | 仅 Apple Development: 8613484685178 (GHJ456FF2D)；**无 Developer ID Application，当前不能公证** |
| 工具链 | Xcode 27.2、notarytool 1.1.4、ruby 2.6.10 |
| git 分支 | codex/worktree-consolidated-2026-07-20，无 upstream、无 tag、1056 提交未推送（origin/master = db9bff7） |
| 远端 | github.com/fighter-99/ImageGalleryXcode |
| gh CLI | 未安装（配 Secrets 需先安装或用网页） |
| 工作树 | 约 190 个修改 / 28 个已暂存新增 / 1 个删除，多媒体改造在途；正式发布必须在收口后的候选提交上 |

## 1. 注册 Apple Developer Program

| 主体 | 需要 | 周期 | 显示名称 |
|---|---|---|---|
| 个人 | Apple ID、双重认证 | 通常 1-3 天 | 个人姓名 |
| 组织 | 再加 D-U-N-S 编号、法人信息 | 1-2 周 | 公司名 |

- 年费 99 USD；只有付费成员才能在门户创建 Developer ID Application 证书。
- 已有 Apple Development 证书（本机 GHJ456FF2D）不代表已付费入会：到 developer.apple.com/account 看 Membership 状态。
- 证书里显示的名称用户可见（系统设置、公证记录），个人/公司先定好。

## 2. 创建 Developer ID Application 证书

1. 钥匙串访问 → 证书助理 → 从证书颁发机构请求证书 → 选「存储到磁盘」→ 继续（RSA 2048）。
2. developer.apple.com → Certificates → + → **Developer ID Application** → 上传刚生成的 CSR → 下载 .cer。
3. 双击 .cer 导入「登录」钥匙串（私钥在同一台 Mac 上生成，必须保留）。
4. 验证：

```bash
security find-identity -v -p codesigning | grep "Developer ID Application"
# 期望一行："Developer ID Application: 名字 (TEAMID)" + 1 valid identity
```

5. 导出 .p12：钥匙串访问 → 我的证书 → 展开该证书 → 右键私钥/证书 → 导出 → 设强密码（就是后面的 APPLE_CERT_P12_PASSWORD）。

安全要求：p12 与密码是本仓库最高机密。不要提交、不要留在桌面或下载目录；上传 Secrets 后本地副本可删。CI 侧由 [release.yml](../.github/workflows/release.yml) 第 132-148 行导入临时钥匙串，job 结束即销毁。

## 3. 准备公证凭据

1. app-specific password：appleid.apple.com → 登录与安全 → App 专用密码 → 生成（账号需开启双重认证），形如 xxxx-xxxx-xxxx-xxxx。
2. 它只给 notarytool 用，不是 Apple ID 主密码；可单独吊销，不影响账号。
3. 本地试跑可选：

```bash
xcrun notarytool store-credentials ig-notary \
  --apple-id "you@example.com" --team-id TEAMID --password "xxxx-xxxx-xxxx-xxxx"
```

进阶（可选，非发布阻塞）：App Store Connect API key（.p8）比 app-specific password 更安全，但当前 release.yml 用 apple-id 流程，换 API key 需改 workflow，单独排期。

## 4. 配置 6 个 GitHub Secrets

名称必须与 release.yml 第 99 行循环完全一致：

| Secret | 值 |
|---|---|
| APPLE_TEAM_ID | Membership 页的 10 位 Team ID |
| APPLE_ID | 公证用的 Apple ID 邮箱 |
| APPLE_ID_PASSWORD | 第 3 步生成的 app-specific password |
| APPLE_CERT_P12_BASE64 | 第 2 步 p12 的 base64 |
| APPLE_CERT_P12_PASSWORD | 导出 p12 时设的密码 |
| APP_SIGNING_IDENTITY | 与钥匙串完全一致的 Developer ID Application: 名字 (TEAMID) |

两种配置方式：

```bash
# 方式 A：网页（无需装工具）
# repo → Settings → Secrets and variables → Actions → New repository secret

# 方式 B：gh CLI
brew install gh && gh auth login
gh secret set APPLE_TEAM_ID --repo fighter-99/ImageGalleryXcode
base64 -i cert.p12 | pbcopy   # 再 gh secret set APPLE_CERT_P12_BASE64，粘贴
```

格式校验（与 release.yml 一致）：TEAM_ID 必须 10 位大写字母/数字；APP_SIGNING_IDENTITY 必须以 `Developer ID Application:` 开头；6 项必须同时存在，部分存在会直接失败而不是静默降级。

配置前后都可以跑本仓库的只读预检：

```bash
./scripts/release-preflight.sh          # 本机证书/工具链/git/Secrets 名称
./scripts/release-preflight.sh --gate   # 额外跑 release-gate.rb
```

## 5. 推送与触发

### 5.1 发布前置质量门（必须全绿）

- [ ] 改造收口，工作树干净，按逻辑边界提交（见收口清单）
- [ ] `ruby scripts/release-gate.rb` 11/11（当前 2 处 C6 待收口）
- [ ] `python3 scripts/run-static-analysis.py` PASS
- [ ] ImageGalleryTests 0 失败（当前 2 个断言滞后于改造）、UI 套件通过
- [ ] 性能预算复测（Grid 快照 / 映射耗时）
- [ ] schema 兼容声明写进发行说明（旧图库打不开，禁止静默清空）
- [ ] MARKETING_VERSION / tag / CHANGELOG 三者一致

### 5.2 推送代码（当前分支没有 upstream）

正式发布由 GitHub Actions 构建，所以代码和 tag 必须先到远端：

```bash
git push -u origin codex/worktree-consolidated-2026-07-20
# 合并到 master 的策略另定；至少确保 tag 指向的提交在远端可见
git push origin HEAD:master   # 仅在确认历史线性/快进时使用
```

### 5.3 干跑 → 正式

```bash
# 干跑：Actions → Release → Run workflow → dry_run=true
# 会做 Developer ID 签名 + 打包 + 校验，跳过 notarytool，不创建 Release

git tag -a v1.0.0 -m "ImageGallery 1.0.0"
git push origin v1.0.0   # 触发 release.yml 正式签名 + 公证 + 发布
```

tag 必须匹配 vMAJOR.MINOR.PATCH（release.yml 第 63 行正则校验）；job 上限 60 分钟，公证等待通常 1-10 分钟。

## 6. 产物与验证

Release 页面资产：`ImageGallery-v1.0.0.dmg`、`ImageGallery-v1.0.0.zip`、`ImageGallery-Chrome-Extension.zip`。

```bash
xcrun stapler validate /Applications/ImageGallery.app
spctl -a -vvv -t exec /Applications/ImageGallery.app
# 期望：accepted, source=Notarized Developer ID
codesign -dv --verbose=4 /Applications/ImageGallery.app
codesign --verify --deep --strict /Applications/ImageGallery.app
lipo -archs /Applications/ImageGallery.app/Contents/MacOS/ImageGallery
# 期望：x86_64 arm64

# 下载链路验证（模拟用户）
curl -L -o /tmp/ig.dmg <release-url>
xattr -l /tmp/ig.dmg   # 应看到 com.apple.quarantine
```

- 挂载 DMG 拖进「应用程序」后双击应直接启动；出现「已损坏」说明公证或 staple 没生效。
- 必须用干净测试账号按 [v1.0 checklist](v1.0-release-checklist.md) 第 4.1 节做托管原图 Time Machine 保全验收，并保存原始输出作为发布证据。
- 公证对象是 .app，不是 DMG：流水线先 staple app 再打 DMG，故 DMG 无需单独公证。

## 7. 分发与后续

- 下载页直接用 GitHub Release；同步更新 [docs/install.md](install.md) 里的下载链接与版本号。
- Chrome 扩展：当前随 app 提供 zip/目录，用户手动「加载已解压的扩展程序」；若要上 Chrome Web Store，需一次性 5 USD 开发者注册并过审（独立任务）。
- Safari 扩展：随 app 一起签名分发，用户在系统设置 → 扩展 中启用，不需要 App Store。
- 自动更新：目前手动下载覆盖。若要做后台更新，需要 Sparkle + EdDSA 签名 + appcast，属于独立任务，不要混进首个公证版本。
- 回滚：保留上一版 DMG 与 Release 草稿；GitHub Release 可随时编辑。

## 8. 失败排查

| 症状 | 原因 | 处理 |
|---|---|---|
| 401 / Invalid credentials | app-specific password 错、用了主密码、TEAM_ID 错 | 重生成专用密码，核对 Membership 的 Team ID |
| 403 / not enrolled | 账号未付费或证书不是 Developer ID | 确认 Membership 状态，重发证书 |
| invalid signature | 嵌套代码（helper / appex / Chrome 资源）签名不全 | 走 archive 构建；手工打包需由内向外逐层签 |
| not signed with a valid Developer ID certificate | 用了 Apple Development 或 ad-hoc | 换 Developer ID Application，APP_SIGNING_IDENTITY 同步改 |
| 公证报 hardened runtime 缺失 | Release 未开 Hardened Runtime | pbxproj Release 配置 ENABLE_HARDENED_RUNTIME = YES（当前已是） |
| spctl rejected | 未 staple 或公证未通过 | 看 `xcrun notarytool log <id>`；通过后 staple 再验 |
| staple 失败 | 公证尚未成功或 ticket 未生成 | 先确认 notarytool submit 成功，再 staple |
| 用户仍被拦 | 系统设置未放行或下载源改写签名 | 指导：系统设置 → 隐私与安全性 → 仍要打开；核对 sha256 |
| universal 校验失败 | 只出 arm64 | release.yml 第 186-191 行会直接失败，回查 ARCHS 设置 |

## 9. 发布检查单

- [ ] 改造收口、工作树干净、提交按逻辑边界拆分
- [ ] release-gate 11/11、run-static-analysis PASS、单测/UI 全绿
- [ ] 版本号、CHANGELOG、tag 一致
- [ ] 旧 schema 不兼容声明写入发行说明与首启提示
- [ ] 6 个 Secrets 齐全，dry_run 通过
- [ ] 公证 + staple + spctl 通过
- [ ] 干净账号安装/首启/数据保全验收并归档证据
- [ ] 下载页、install.md、上一版 DMG 留档

## 10. 责任与时间

| 步骤 | 责任 | 预计 |
|---|---|---|
| 注册 Apple Developer Program | 用户 | 1-3 天（组织 1-2 周） |
| 证书 + app-specific password + 6 Secrets | 用户 | 30-60 分钟 |
| 收口 + 门禁转绿 + 证据 | 我（改造停笔后） | 2-4 小时 |
| dry_run + 正式 tag | CI | 各 10-20 分钟 |
| 公证验证 + 干净账号验收 | 用户 + 我 | 约 30 分钟 |

最短路径：账号批下来当天，改完 Secrets、跑一次 dry_run、打 tag，当天就能出公证包。
