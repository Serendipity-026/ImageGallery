# ImageGallery 项目迁移与清理方案（仅评估，未执行任何删除/修改）

> 生成时间：2026-11-19
> 状态：**只读评估**。本文档不删除、不修改任何文件，所有操作项均待你确认后另行执行。

---

## 一、目录结构总览与用途

### 外层目录 `~/Desktop/软件设计/ImageGallery/`（本身不是 git 仓库）

| 路径 | 体积 | 用途 | 处置建议 |
|---|---|---|---|
| `ImageGallery/` | 1.5G | 真正的 git 仓库（见下表细分） | **保留** |
| `.workbuddy/` | 184K | 项目记忆（`memory/*.md` 工作日志 + 长期约定），跨会话开发上下文 | **保留**（系统硬性要求，不可删） |
| `ImageGallery_macOS原生体验与ApplePhotos对标专项审查_V1.0.md` | 40K | 历史专项审查报告 | **保留** |
| `docs/reviews/ImageGallery-settings-native-v2/` | 16K | 设置页原生感评估（overview.md + 报告） | **保留** |
| `.DS_Store` | 8K | macOS 目录元数据 | 可删（自动重建） |
| `default.profraw` | 0B | 空代码覆盖采样残留 | 可删 |

### git 仓库 `ImageGallery/` 内部

**源码与工程（必须保留，均为受版本控制内容）**

| 路径 | 体积 | 用途 |
|---|---|---|
| `ImageGallery/` | 4.7M | 主应用源码。App / Core(缓存·常量·日志·元数据·性能·撤销·工具) / Domain(模型·统计) / Features(浏览器扩展·导入·照片查看器·Sheet) / Presentation(状态·ViewModel) / Scenes(主窗口·设置) / Services(AppleScript) / UI(无障碍·组件·设计令牌·模型) |
| `ImageGallerySafariExtension/` | 72K | Safari Web 扩展（含 entitlements、Info.plist） |
| `NativeHost/ChromeNativeHost/` | 16K | Chrome 原生消息宿主（3 个 Swift 文件，由脚本编译） |
| `Shared/` | 4K | `RemoteImageHostPolicy.swift`（跨 target 共享策略） |
| `BrowserExtensions/Chrome/` | 100K | Chrome 扩展（manifest / background / picker / 图标） |
| `ImageGalleryTests/` | 1M | 单元测试（含静态契约、AppleScript、Chrome 宿主测试） |
| `ImageGalleryUITests/` | 164K | UI 测试 + test-fixtures |
| `ImageGallery.xcodeproj/` | 64K | Xcode 工程（`project.pbxproj` + 共享 scheme） |
| `ImageGallery.xctestplan` | 4K | 测试计划（含环境变量条目） |

**文档（保留）**

| 路径 | 体积 | 用途 |
|---|---|---|
| 根级 `README/ARCHITECTURE/CHANGELOG/CONTRIBUTING/HANDOFF/LICENSE/SECURITY/TESTING/PERFORMANCE_BASELINES.md` | 约 700K | 仓库门面与规范文档（CONTRIBUTING 含 macOS 原生设计约定） |
| `docs/` | 37M | 架构/ADR/审计/设计/证据/评审/商店文档 + V6.* 变更摘要。其中 37M 里几乎全部是 `docs/audit/evidence/*.png`（143 张审计截图，**已被 git 跟踪**） |

**脚本与工具（保留）**

| 路径 | 用途 |
|---|---|
| `scripts/` (584K) | 门禁脚本：`release-gate.rb`、`run-static-analysis.py`、`run-acceptance.sh`、`clean-build-caches.sh`、`bug-scan.py`（根级）、`scans/*`（静态扫描）、`tests/*`（契约测试）、`hooks/commit-msg`（→ `../check-commit-msg-noise.sh` 相对符号链接）、Chrome 宿主构建/安装脚本等 |
| `.github/` | ISSUE_TEMPLATE + `workflows/release.yml`、`test.yml`（GitHub Actions CI） |

**版本控制与本地工具**

| 路径 | 体积 | 处置 |
|---|---|---|
| `.git/` | 111M | 完整提交历史 + 2 个 pack + 6 个 `tmp_pack_*` 残留（7.6M） | **保留**，残留 pack 可 `git gc` 清理 |
| `.codex/` | 8K | Codex 桌面应用元数据（`config.toml` + `environments/environment.toml`），已被 `.gitignore` 忽略 | 本地工具配置，可重建，见「五」 |

**构建产物 / 缓存 / 日志（可安全删除，全部可重新生成）**

| 路径 | 体积 | 说明 |
|---|---|---|
| `build/` | **1.3G** | 自定义 DerivedData 输出：`DD-release-v5/`(1.0G)、`DD-shell/`(349M) 为编译中间产物；`build/NativeHost/ImageGalleryNativeHost` 为编译出的宿主二进制；`build/store/ImageGallery-WebCollection-1.1.zip` 为打包成品（可重新打包） |
| `default.profraw` | 4K | 代码覆盖采样文件（`.gitignore` 已忽略） |
| `scripts/__pycache__/`、`scripts/tests/__pycache__/` | 数十 KB | Python 字节码缓存 |
| `.git/objects/pack/tmp_pack_*` | 7.6M | 早前 `git repack/gc` 中断残留的临时 pack |
| `.DS_Store`（各目录） | 少量 | macOS 元数据 |
| `ImageGallery.xcodeproj/xcuserdata/`、`project.xcworkspace/xcuserdata/` | 少量 | Xcode 用户态数据（`.gitignore` 忽略），新机器自动重建 |

---

## 二、必须保留的文件（迁移时逐项核对）

1. 整个 `ImageGallery/` git 仓库（含 `.git/`、源码、`docs/`、`scripts/`、`.github/`、所有根级 `.md`、`.gitignore`、`ImageGallery.xcodeproj/project.pbxproj` 与 `xcshareddata`）。
2. 外层 `.workbuddy/` 记忆目录（不在 git 内，**极易被漏拷**）。
3. 外层两份评审文档：`ImageGallery_macOS原生体验与ApplePhotos对标专项审查_V1.0.md`、`docs/reviews/ImageGallery-settings-native-v2/`。
4. 相对符号链接 `scripts/hooks/commit-msg`（拷贝时需保留链接属性，见「六」）。

> 说明：仓库**无 SPM / CocoaPods / Carthage 依赖清单**（`Package.swift`/`Podfile`/`Cartfile` 均不存在），完全自包含，迁移后无需联网拉依赖即可编译。

---

## 三、可安全删除 / 可重新生成（迁移前建议清理，可释放约 1.31G）

| 项 | 体积 | 风险 | 重新生成方式 |
|---|---|---|---|
| `build/`（整个） | 1.3G | 无（纯构建产物） | `scripts/run-acceptance.sh` 或 `xcodebuild -derivedDataPath` 重新构建 |
| `.git/objects/pack/tmp_pack_*`（6 个） | 7.6M | 无（gc 残留） | `git gc --prune=now` |
| `default.profraw`（根级 0B + 仓库内 4K） | 4K | 无 | 下次 `-profile-generate` 运行自动生成 |
| `scripts/__pycache__/`、`scripts/tests/__pycache__/` | <100K | 无 | 运行 Python 脚本自动重建 |
| 各级 `.DS_Store` | <100K | 无 | Finder 自动重建 |
| `ImageGallery.xcodeproj/xcuserdata/`、`project.xcworkspace/xcuserdata/` | <100K | 无（含你的窗口/断点个人偏好，若不 care 可删） | Xcode 打开工程自动重建 |

**总可释放空间 ≈ 1.31 GB**（其中 build/ 占 1.3G，为绝对大头）。

---

## 四、需谨慎确认的项（不要直接删）

1. **`build/store/ImageGallery-WebCollection-1.1.zip`**：是打包好的 Chrome 扩展成品。虽可重新打包，但若你现在就想对外分发这一份，先确认无本地修改丢失再删。
2. **`docs/audit/evidence/*.png`（143 张，约 37M）**：已被 git 跟踪。删除本地副本不影响历史（`git checkout` 可还原），但会让工作区变脏，且会永久增加仓库体积。**建议保留**，除非你想做历史瘦身（`git filter-repo`，高风险，不建议迁移时做）。
3. **`build/NativeHost/ImageGalleryNativeHost`**：编译出的宿主二进制。若你已在 Chrome 里配置了 `~/Library/Application Support/.../com.iridescent.ImageGallery.*.json` 指向这个二进制，删除后需重装（`scripts/install-chrome-native-host.py`）。
4. **`.codex/` 里的 `environments/environment.toml`**：引用了 `./script/build_and_run.sh`，而 `script/` 是 `.gitignore` 忽略的本地目录（git 里无 `script/`，只有 `scripts/`）。迁移到新盘后该“Run”动作会失效，需按新路径重建本地 `script/` 或改 `.codex` 配置。
5. **git 分支未推送状态**：当前分支 `codex/worktree-consolidated-2026-07-20`，远程仅有 `origin/master`（`https://github.com/fighter-99/ImageGalleryXcode.git`）。本地另有 `master`、`codex-consolidate-worktree`、`codex-wip-checkpoint`、`codex/worktree-safety-*` 等分支。**迁移前确认这些分支是否已推送或有单独备份**，避免拷贝漏掉或依赖本地唯一提交。
6. **Xcode 工程签名**：`CODE_SIGN_STYLE = Manual`、`DEVELOPMENT_TEAM = ""`（空）、Bundle ID `com.iridescent.ImageGallery`，主 target 用临时/ad-hoc 签名，无需 Apple 账号即可构建。**若未来要上架/公证/给他人分发**，需在新机器填入你自己的 Team ID 并改用证书签名——迁移不影响 ad-hoc 构建，但影响分发。

---

## 五、迁移后可能需要更新的路径 / 环境变量 / 脚本 / 工具设置

### 1. 几乎无需改动的（已用相对路径/环境变量，跨盘安全）
- 所有脚本用 `ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"` 定位仓库根，**不依赖绝对路径**。
- `install-chrome-native-host.py` 用 `Path.home()`，落到 `~/Library/Application Support`，与项目位置无关。
- `project.pbxproj` 中无任何 `SOURCE_ROOT`/绝对路径硬编码。
- 源码里仅 2 处绝对路径，均在测试中：`ChromiumHostInstallerTests.swift:189` 是 mock 字符串（`~/...`，非真实路径，无害）；`ExtensionAccessTests.swift:170` 是一行过期注释（可顺手改，不影响运行）。

### 2. 需要在新机器/新盘重建或确认的

| 项 | 位置 | 需要做什么 |
|---|---|---|
| Xcode 本地构建环境变量 | 终端命令行 | 本机受限环境需 `OTHER_SWIFT_FLAGS="-disable-sandbox"` + 全新 DerivedData（这是当前机器 runner 的限制，新机器如无此问题可省略） |
| DerivedData 路径 | 构建命令 | 脚本默认用 `-derivedDataPath`（run-acceptance 用 `$TMPDIR/ImageGallery-*`）；`build/` 目录是项目自定义 DD 落点，删掉后重新构建即可 |
| 测试环境变量 | `ImageGallery.xctestplan` | `IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES`（默认 `isEnabled=false`），无绝对路径，无需改 |
| Chrome 原生宿主注册 | `~/Library/Application Support/Google/Chrome/NativeMessagingHosts/` | 迁移后重跑 `scripts/install-chrome-native-host.py` + `scripts/build-native-host.sh` 重新注册/编译 |
| Safari 扩展 | 系统 Safari 开发菜单 | 迁移后需在 Safari「开发 → 允许未签名扩展」重新启用（沙盒/签名随本机） |
| 应用运行数据（用户数据） | `~/Library/Containers/com.iridescent.ImageGallery/` | 这是沙盒容器数据（照片库/设置），**不随项目目录迁移**，属用户数据，按需单独迁移 |
| Codex 工具配置 | `.codex/` | 重建 `script/build_and_run.sh` 本地脚本，或改 `.codex/environments/environment.toml` 的 `command` 指向新脚本 |
| git remote / 凭证 | `.git/config`、`~/.gitconfig` | remote 已指向 GitHub，拷贝 `.git/` 会带上 remote；**凭证/SSH key 存在用户目录**，新机器需重新配置 |
| `.workbuddy` 记忆 | 外层目录 | 手动一并拷贝（不在 git 内，漏拷即丢失项目开发记忆） |

---

## 六、建议迁移步骤与检查清单（执行前请逐条确认）

> 以下命令为**建议**，未执行。请确认后再操作。

### 阶段 A：迁移前清理（可选，释放约 1.31G）
1. `scripts/clean-build-caches.sh`（默认干跑，确认后 `--apply` 删除 `build/`）。
2. `git -C ImageGallery gc --prune=now`（清掉 7.6M tmp_pack 残留）。
3. 删除各级 `.DS_Store`、`*.profraw`、`scripts/**/__pycache__/`。

### 阶段 B：拷贝（关键：保留符号链接与隐藏目录）
```bash
# 整层拷贝（含 .workbuddy、.git、隐藏文件），保留符号链接
rsync -aH --info=progress2 \
  "~/Desktop/软件设计/ImageGallery/" \
  "/Volumes/新硬盘/目标路径/ImageGallery/"
```
- `-a` 保留权限/时间戳、`-H` 保留硬链接；务必包含隐藏目录（`.git`、`.workbuddy`、`.codex`）。
- 若用 Finder 拖拽，注意隐藏目录可能不显示，建议用 `Cmd+Shift+.` 显示后再拷贝，或直接用 rsync。

### 阶段 C：迁移后验证清单
1. `git -C <新路径>/ImageGallery status` → 应显示 `clean` 或与迁移前一致；`git remote -v` 指向 GitHub。
2. `ls -la <新路径>/ImageGallery/scripts/hooks/commit-msg` → 仍是符号链接指向 `../check-commit-msg-noise.sh`。
3. 确认 `.workbuddy/memory/*.md` 已拷贝到新外层目录。
4. `xcodebuild -project ImageGallery.xcodeproj -list` → 能列出 target/scheme，无路径错误。
5. 全新构建（必要时加 `-disable-sandbox` 与全新 `-derivedDataPath`），跑契约测试 + `run-static-analysis.py` + `release-gate.rb`。
6. `open -a ImageGallery.app` 启动（**勿直接 exec 二进制**，见项目约定）。
7. 重跑 `scripts/build-native-host.sh` + `scripts/install-chrome-native-host.py`，Chrome 扩展重新加载；Safari 扩展重新启用。
8. 抽查 git 各分支是否都迁移成功（`git branch -a` 对比迁移前）。

---

## 七、风险提示汇总

- **唯一大风险是误删 `build/store/*.zip`（成品）或 `.workbuddy/`（记忆）**——前者可重打包、后者不可重建。
- `docs/audit/evidence` 的 37M 截图是 git 跟踪内容，**不建议**在迁移时删除。
- 所有「可删」项合计 1.31G，其中 1.3G 是 `build/`，删除无任何功能风险。
- 迁移本身**不影响代码可运行性**：工程无外部依赖、无绝对路径硬编码、ad-hoc 签名跨机器可构建。
