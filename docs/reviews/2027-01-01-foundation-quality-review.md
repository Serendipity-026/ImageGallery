---
id: REVIEW-FOUNDATION-2027-01-01
title: ImageGallery 基础质量审查报告
type: review
status: accepted
version: 1.0
created: 2027-01-01
updated: 2027-01-02
scope: 结构性债、运行时验证与工程基础能力复核
---

# ImageGallery 基础质量审查报告

> 迁移说明（2027-01-02）：本文是 2027-01-01 只读审查报告的入库版本；R-01～R-13 的原文数字保留为当时快照，文末「落地状态」记录截至 2027-01-02 的处理结果。当前状态以 [engineering-health](../quality/engineering-health.md)、[runtime-verification-log](../quality/runtime-verification-log.md) 与 [v1.0-release-checklist](../v1.0-release-checklist.md) 为准。

- **审查日期**：2027-01-01
- **审查对象**：仓库 `ImageGallery/`，`master` 分支 `b0367c32`（工作树干净，本地仅此一个分支）
- **审查方式**：只读审查（未修改任何代码/配置）。核对 git 历史与远端状态、工程配置（`project.pbxproj`、测试计划、CI workflow）、目录与文件分布、`engineering-health.py` 全量指标、注释/文件头现状、测试资产、文档与仓库体积，并复跑只读门禁。
- **本轮复跑结果**：`unittest` 158/158 通过；`run-static-analysis.py` PASS（22 项 gate）；`engineering-health.py --check` PASS；`release-gate.rb` 11/11；`check-project-layout.py` 通过；`bug-scan.py --check` 0 findings。本轮**未**运行 `xcodebuild`（运行时验证状态引用前序记录，见 R-01）。

---

## 一、总体结论

**静态工程质量扎实，运行时验证闭环尚未完成，结构性风险集中在"大类型 / 高复杂度函数"和"验证体系"两块。**

项目经过多轮治理后，已经具备相当好的"可检查纪律"：分层越界清零、超 400 行文件清零、缺陷扫描 0、契约测试 158 项、22 项静态门禁、发布门禁 11 项，分支也收拢为单一主线并写清规则。作为继续重构的基础，这套静态防线是可信的。

但"基础工作是否扎实"不能只看静态门禁。当前最大的问题是：**最近 33 个提交（全部重构与治理提交）从未在 CI 或运行时测试中执行过**——分支未推送、本地测试运行器无法启动测试会话、UI 冒烟脚本从未实际运行。静态门禁全绿只能证明"结构和约定没坏"，不能证明"行为没坏"。其次是结构性债：`GridViewModel` 等超大类型仍有 900–2,600 行量级、89 个复杂度候选函数、单一模块导致分层只靠脚本约束，以及存量规范债（577 个文件整体在豁免基线内）。

### 分维度评级

| 维度 | 评级 | 主要依据 |
|---|---|---|
| 目录与文件结构 | 良好 | 577 个生产 Swift 文件按 9 个顶层层组织；超 400 行文件 0；但有 4 个目录已顶到 15 文件上限，且无分层内容量余量 |
| 模块职责划分 | 合格 | 分层依赖 0 例外（0 edge / 0 symbol）；但分层只由脚本校验，全部代码在同一模块内，编译器不强制边界 |
| 命名与组织规范 | 合格 | 命名总体统一；但 `UI/Models/` 现只放平台映射扩展，名不副实；注释语言与文件头新旧混杂 |
| 依赖与配置管理 | 合格 | 无第三方包依赖，无 `Package.resolved`；但配置集中在手写 `pbxproj`，warnings-as-errors 只在 CI 命令行开启，Swift 仍为 5.9 模式 |
| 代码可读性 | 合格 | 已拆 15+ 轮；但 89 个复杂度候选、多个千行级类型仍影响阅读与改动成本 |
| 一致性与可维护性 | 合格 | 约定文档齐全（CONTRIBUTING / ARCHITECTURE / code-style / documentation）；但存量 577 文件全量豁免、200 文件含中文注释、`swift-format --strict` 整库 6,549 条诊断 |
| 重复代码 | 良好 | 重复窗口仅 9 处，均为小段镜像/孪生命令；风险低 |
| 潜在缺陷 | 良好（静态）／待运行时确认 | `bug-scan` 0 findings（0 HIGH / 0 MED）；`fatalError` 仅 `init(coder:)` 模板；但 89 个复杂度候选聚集在缩略图、导入、文档预览等路径 |
| 测试与构建配置 | 待加强 | 测试资产规模充足（1,465 个 `@Test` + 299 个 UI 用例、关键事务失败路径有测试）；但无覆盖率度量、UI 测试仅手动触发、本机与 CI 均未在最新提交上跑过、测试计划固定 zh-Hans/CN |

---

## 二、问题清单（按严重程度）

### 严重

#### R-01 运行时验证闭环缺失：当前 HEAD 的 33 个提交从未被 CI 或运行时测试验证

- **证据**
  - 本地仅 `master` 一个分支，**无 upstream**；`origin/HEAD` 仍指向旧分支 `origin/codex/worktree-consolidated-2026-07-20`，`master` 领先其 33 个提交（`git rev-list --left-right --count` = `0 33`）。
  - CI（`.github/workflows/test.yml`）配置了 `push: branches: [master]` 与 `pull_request: branches: [master]`，会构建并跑完整 `ImageGalleryTests`，但从未在这些提交上触发。
  - 前序记录显示本机 `xcodebuild test-without-building` 卡在测试会话启动（runner 限制），最近一次定向复跑（`ContentViewModelImportTests` 等 4 个套件）未产出任何结果。
  - `scripts/run-ui-smoke.sh` 虽已登记到 `TESTING.md` / `scripts/README.md`，但从未实际运行；CI 的 `ui-test` job 仅在手动 `workflow_dispatch + ui_tests=true` 时执行。
- **影响范围**：全部 33 个未推送提交，涉及播放会话、回收站永久删除事务、导入管线、设置加载、GridViewModel 协作对象、分层迁移与 3 个测试目标的并发升级；`ImageGalleryTests`（172 文件 / 1,465 `@Test`）与 `ImageGalleryUITests`（58 文件 / 299 用例）均未在最新代码上执行。
- **风险**：重构引入的行为回归（取消时序、代次守卫、回滚顺序、并发隔离细节）完全依赖静态检查兜底；一旦推送后 CI 大面积失败，33 个提交叠加排查成本高；静态门禁全绿会给出"已验证"的错误安全感。
- **改进建议**
  1. 尽快推送 `master`（`git push -u origin master`）或开 PR，让 CI 实际执行 `build` + 全量 `ImageGalleryTests`，保留 xcresult 证据；若失败按提交分段定位。
  2. 在可交互图形会话的本机或专用 runner 上跑一次 `scripts/run-ui-smoke.sh`，记录环境、耗时与截图。
  3. 在 PR 模板与发布检查清单中增加"最新提交已通过运行时测试（附 run URL / xcresult）"硬性勾选项；治理类提交也适用。
  4. 将 `scripts/run-ui-smoke.sh` 接到发布前固定流程（手动或 `workflow_dispatch` 固定入口皆可），避免"有脚本无记录"。

### 高

#### R-02 超大类型仍是主要结构性风险：文件不超 400 行，但类型按"片段累加"达到千行级

- **证据**（`engineering-health.py` 类型视图）：
  - `GridViewModel`：2,657 行 / 24 个片段 / 102 个函数 / 130 个变量
  - `PhotosMainContentView`：1,685 行 / 10 片段；`ContentViewModel`：1,193 行 / 16 片段
  - `PhotosMainWindowView`：1,150 行 / 4 片段；`NativePhotoCollectionItem`：1,140 行 / 6 片段
  - `ImportViewModel`：916 行 / 8 片段；`ImageImporter`：751 行 / 6 片段；`PhotoDetailView` 691 行、`FilterPanelView` 569 行、`PhotoDetailViewModel` 567 行、`AppRuntimeEnvironment` 565 行
- **影响范围**：主窗口网格、内容视图模型、导入、详情与筛选面板——都是高频改动区。
- **风险**：单文件预算并未约束"类型体量"，拆分只是把行数摊进多个文件，责任边界仍集中；多人协作冲突面大；`@Observable` 类型的 130 个变量意味着观察依赖与状态来源难以审计，改动更易触发 SwiftUI 过度刷新或并发隔离问题。
- **改进建议**
  - 像 `GridViewModel` 一样继续按"所有权"抽离（选区、批量操作、导航、布局状态、面板状态），目标是让主类型只保留协调职责与少量转发属性。
  - 在 `engineering-health.py` 增加**按类型行数/变量数的预算**（如 `types` 字段的 `>1200 行` 只减不增），把约束从文件级提升到类型级；先记录基线，不追求一次大拆。
  - 大类型改动必须以运行时测试通过为前提（依赖 R-01 闭环）。

#### R-03 仍有 89 个函数超过复杂度提示阈值，且集中在 I/O、缩略图与导入路径

- **证据**（`engineering-health.py` 候选前 12）：
  - `DocumentThumbnailGenerator.image` 83 行 / 24 分支；`VideoThumbnailGenerator.image` 66 行 / 24 分支
  - `PhotosMainContentView+SharedTransition.startFlightTask` 76 行 / 20 分支 / 深度 4
  - `PhotoDetailKeyboardHandler.handleWindowKeyEvent` 68 行 / 19 分支
  - `PhotoSearch.matches` 43 行 / 18 分支 / 5 参数；`PhotoStats+Grouping.matchesSmartFolderFilter` 27 行 / 17 分支
  - `PhotoStatsSnapshot.compute` 61 行 / 17 分支 / 深度 6 / 8 参数；`DiskDirectory.read` 44 行 / 17 分支
  - `ContentViewModel+Selection.restoreSelection` 38 行 / 17 分支；`MainWindowFocusedActions+Factory.make` 145 行 / 16 分支 / 7 参数
  - 另有 `ThumbnailRequestPipeline.image`（15 分支）、`AppRuntimeEnvironment+UITestSupport`（15 分支 ×2）、`DiskBrowser.readDirectory`（15 分支）、`ChromiumHostInstaller.install`（14 分支）等
- **影响范围**：缩略图生成与缓存、文档/视频预览、搜索与智能筛选、键盘分发、窗口动作工厂、磁盘遍历。
- **风险**：分支与嵌套集中处最容易出现边界漏判（取消、空轨道、损坏文件、符号链接、大小写/路径归一化）；高复杂度也显著提高单元测试枚举分支的成本。
- **改进建议**
  - 按"风险 × 调用频率"排优先级，优先拆 `DocumentThumbnailGenerator.image`、`VideoThumbnailGenerator.image`（24 分支）与 `startFlightTask`、`handleWindowKeyEvent`，沿用前几轮"保持 guard 顺序与错误映射逐字一致"的拆法。
  - 为拆出的纯分支函数补针对性单测，避免只靠源码文本契约。
  - 把健康检查的复杂度统计接入 CI 增量门禁：新增或修改函数不得比基线更复杂（"只减不增"），而不是只做一次性清理。

#### R-04 分层边界靠脚本校验，不靠编译器/模块隔离；缺少可秒级反馈的纯逻辑测试入口

- **证据**
  - 全部 577 个生产 Swift 文件在同一个 app 模块内（`Domain` 79、`Core` 55、`UI` 67 等只是目录，不代表编译期边界），所有类型默认 `internal` 互相可见；`layer-boundaries` 是 `run-static-analysis.py` 里的 Python 正则扫描。
  - 没有 `Package.swift`；`ImageGalleryTests` 必须通过 `xcodebuild` 在 app host 中运行，无法用 `swift test` 只跑纯模型逻辑。
- **影响范围**：`Domain`/`Core` 的纯模型与 UI/AppKit 依赖的隔离、所有后续重构与新人提交。
- **风险**：分层规则可被新写法绕过（正则扫描覆盖不到的模式），回归只在门禁阶段暴露；测试反馈依赖整套 Xcode 工程构建，加重了 R-01 的本机验证困难；单模块也让依赖关系只能靠文档和脚本理解。
- **改进建议**
  - 先做可行性验证（不改现有结构）：把 `Domain`（纯 Foundation）尝试抽为本地 Swift Package（或独立 framework target），让编译器直接拦住 `import SwiftUI/AppKit`；若因 SwiftData/`PersistentModel` 或 `@Observable` 依赖暂时不可拆，至少拆出无 SwiftData 的部分。
  - 在 CI 保留现有 `layer-boundaries` 门禁作为兜底；把关键纯逻辑（重命名模板、筛选匹配、时间/路径归一化、几何计算）逐步迁到可用 `swift test` 秒级运行的包。

#### R-05 测试与构建反馈体系存在结构性缺口：无覆盖率、UI 测试非常态、跳过项无台账、测试计划单语言

- **证据**
  - 仓库内没有任何覆盖率采集或阈值配置（`grep xccov/coverage` 仅命中 PR 模板的一行提醒）。
  - CI 的 `unit` 测试在 `build` job 内联执行（`-only-testing:ImageGalleryTests`）；`ui-test` job 仅 `workflow_dispatch` 手动触发，且注释说明托管 runner 无法可靠运行 UI 套件。
  - `ImageGallery.xctestplan`：语言固定 `zh-Hans`、区域 `CN`、`parallelizable: false`、性能基线环境变量默认关闭。
  - 11 处 `XCTSkip` / `.disabled`（键盘全键盘访问、宽窗、性能基线、Time Machine 属性、library-scale 环境变量等），没有集中的复核清单与周期。
  - 测试文件体量：`MediaPlaybackUITest.swift` 1,520 行（全库最大），`ContentViewModelBatchTests.swift` 884 行，`SharedTransitionUITest.swift` 752 行，`GridViewModelCacheTests.swift` 674 行，`ImmersiveViewTest.swift` 673 行，`ContentViewModelImportTests.swift` 653 行，`NativePhotoGridColumnPolicyTests.swift` 635 行。
  - 另有多份契约测试以源码文本切片/正则断言行为（本轮前序拆分已多次要求同步修改这类测试，例如 `test_web_extension_contracts.py`）。
- **影响范围**：回归防护强度、发布判断、重构速度。
- **风险**
  - 缺少覆盖率数据时，"哪些关键路径有测试"只能靠人工判断；后续继续拆分时容易删掉唯一覆盖。
  - UI 回归长期只有"手动触发且托管 runner 不稳定"一条路径；二进制/窗口级问题会持续漏到人工验收。
  - 测试计划固定 `zh-Hans/CN`，其他语言的运行时布局与文案回归只能靠目录审计，不会进入 Swift 测试。
  - 文本契约与实现结构强耦合，每次拆分都要同步维护，存在"契约通过但行为已变"与"契约误报"两头风险。
- **改进建议**
  1. CI 增加 `xccov view --report`（或 `xcresulttool`）产出覆盖率并归档；首轮只记录基线，第二轮机对关键模块（`PhotoStorage`、`RecycleBinService`、备份/恢复、导入事务、`PhotoMetadata`）设"只减不增"阈值。
  2. 给 UI 测试建立可用的固定执行环境（自托管图形 runner 或发布前本机必跑清单），并把 `run-ui-smoke.sh` 的失败纳入发布阻塞项。
  3. 为 11 处跳过项建立台账（原因、替代验证方式、复核周期）；把 `MediaPlaybackUITest` 等 600+ 行测试按场景拆分。
  4. 测试计划增加多语言配置（至少 `en`），关键 UI 文案/布局用例按语言参数化。
  5. 文本契约只保留结构边界（分层、禁止依赖、预算），关键行为断言逐步迁到运行时测试。

#### R-06 发布姿态"文档就绪，实机未验"，且最新候选未做过发布链路干跑

- **证据**
  - Debug 配置关闭 App Sandbox（`ENABLE_APP_SANDBOX = NO`），Release 才启用沙盒与 Hardened Runtime；`release-gate.rb` 只校验 Release 配置。
  - 发布清单第 4.2 节（Release 配置下文件访问 / AppleScript / 安全书签手工验证）尚未执行，无记录。
  - 无任何发布 tag；`release.yml` 为手动触发，公证/签名依赖 GitHub Secrets；最新候选 `b0367c32` 上未重跑 dry-run。
  - `SWIFT_TREAT_WARNINGS_AS_ERRORS=YES` 只出现在 CI 命令行，工程配置本身未设；本机构建不会因告警失败。
- **影响范围**：发布交付、签名/沙盒相关能力（书签、AppleScript、受管图库路径访问）。
- **风险**：Debug 下验证过的能力不等于 Release 行为；书签失效、沙盒路径拒绝、AppleEvent 权限类问题只会在签名版暴露；公证/打包步骤在候选提交上未验证，发布前才发现问题的概率高。
- **改进建议**
  - 在 `b0367c32` 或首个可发布候选上执行一次 `release.yml` dry-run（不发布 GitHub Release）并归档产物校验记录。
  - 按清单 §4.2 在 Release 构建下完成三项手工验证并留档（应用版本、构建配置、macOS/Xcode 版本、结果）。
  - 把 `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` 写入工程配置（至少 app 与两个测试目标），避免只在 CI 生效；同时为 `.github/workflows` 之外的本机构建提供同口径脚本。
  - 发布前置条件（凭据、公证、tag 策略）明确列为外部阻塞项，不混入代码质量结论。

### 中

#### R-07 规范债：577 个存量文件整体位于豁免基线内，224 个缺标准文件头、200 个含中文注释，格式检查无法强制

- **证据**
  - `scripts/comment-style-baseline.json` 的 `legacyFiles` 为全部 577 个生产文件——即当前门禁**只约束未来新增文件**。
  - 实测：224/577 缺标准文件头；200/577 注释含中文，其中 `Domain` 58/79、`Presentation` 35/77、`Features` 33/86、`Core` 21/55、`UI` 20/67、`Services` 16/62、`Scenes` 13/133.
  - `xcrun swift-format lint --strict --configuration .swift-format --recursive ImageGallery` 输出 6,549 条诊断（exit 1）；当前只作为可选脚本检查改动文件。
- **影响范围**：全部存量源码的可读性与一致性；新人遵循"英文注释 + 标准文件头"时面对的双重现状。
- **风险**：豁免基线覆盖 100% 存量，意味着规则实际上尚未改善存量；随着文件被拆分/重命名（本轮已发生 15+ 次），如果未同步维护基线，可能出现门禁误报或再次整体豁免；格式与注释风格长期双轨。
- **改进建议**
  - 采用"触碰即偿还"：任何对存量文件的实质性改动，同步把该文件注释译成英文并补标准文件头，随后从基线移除；基线数量只减不增并纳入审查指标。
  - 在 CI 对**改动的文件**执行 `swift-format lint --strict`（增量强制，不要求整库通过），先把门禁落到 diff 范围。
  - 把基线数量与中文注释文件数写进 `docs/quality/engineering-health.md` 作为跟踪项。

#### R-08 仓库体积与二进制资产：`.git` 477 MB、`docs/evidence` 403 MB、1,220 个受控二进制文件，另有打包垃圾残留

- **证据**
  - `.git` 目录 477 MB；`docs/evidence` 工作树 403 MB；受控 png/jpg/mov/pdf/zip 等 1,220 个；最大单文件约 2.9 MB 的截图。
  - 未使用 Git LFS；按 P0-3 决定存量截图/录屏冻结（不迁移、不清理历史），仅靠 420 MB 预算约束新增。
  - `git count-objects -vH` 报告 6 个 `tmp_pack_*` 垃圾文件（`.git/objects/pack/`）。
  - 本地未跟踪的 `build/`（152 KB）、`script/`、`.codex/`、多处 `.DS_Store` 属于忽略项，无版本影响。
- **影响范围**：克隆/CI checkout 耗时、备份与磁盘占用、长期仓库健康。
- **风险**：证据目录只会增长；每次证据入库都会永久进入历史；新人或 CI 拉取成本高；`tmp_pack_*` 表明曾有中断的传输/打包，虽无害但提示仓库传输稳定性。
- **改进建议**
  - 在确认无并发 git 操作后清理 `.git/objects/pack/tmp_pack_*`（或 `git gc --prune=now` 时自动处理），并检查远端完整性。
  - 对新增证据设定"单文件 ≤ 1–2 MB、必须压缩、优先 PNG→JPEG/WebP"的上传规范；超过预算的录屏外置（Release 资产或文档链接）而不是入库。
  - 评估是否需要重新讨论冻结决定（例如未来迁移大二进制到 LFS 的成本），至少把 `.git` 体积加入季度健康指标。

#### R-09 文档体量与时效管理：307 份文档、超长 CHANGELOG 与外部审查记录

- **证据**
  - `docs/` 下 307 个 Markdown；根文档合计约 10,300 行，其中 `CHANGELOG.md` 8,960 行、`CONTRIBUTING.md` 512 行、`TESTING.md` 457 行。
  - `HANDOFF.md` 日期停留在 2026-12-27，正文锚定旧提交（`646c79ca`、`9437e025`）与旧阶段结论，未指向本轮之后的治理状态。
  - 质量审查记录 `quality-review-2026-12-31.md` 位于仓库**外**的工作区根目录，未纳入 git 版本管理。
- **影响范围**：新人上手、审查可追溯性、文档可信度。
- **风险**：交接文档引用的恢复点与状态已落后 30+ 个提交；审查结论不随仓库版本流转，协作者克隆后看不到；超长 CHANGELOG 降低检索效率。
- **改进建议**
  - 将 `quality-review-2026-12-31.md` 迁入仓库（如 `docs/reviews/` 或 `docs/quality/`），在 `docs/reviews/README.md` 索引登记。
  - `HANDOFF.md` 改为"当前状态指针 + 如何查询最新状态"，不写死提交号与阶段清单；或明确标注为历史快照并移到 `docs/archive/`。
  - 按年份拆分 `CHANGELOG.md`（保留根入口索引），并加一个"最后更新日期"校验项。

#### R-10 工具脚本治理：46 个条目、多语言混用、部分一次性脚本与未接入门禁的扫描器

- **证据**
  - `scripts/` 共 46 个条目，含 Python / Ruby / Shell / Swift；其中 `phase7-*`、`record-phase7-*`、`summarize-phase7-*` 等阶段性一次性脚本与日常门禁混放。
  - `scripts/scans/` 有 12 个扫描/审计脚本，仅 `private-accessor-scan`、`toolbar-i18n-scan`、`log-privacy-scan` 等进入 `run-static-analysis.py`；其余（`animation-hotpath-scan`、`magic-number-scan`、`enum-completeness-scan`、`swift6-mode-scan`、`swiftdata-query-audit`、`audit-business-v4`、`icon-frequency-scan`、`typography-audit`）未接门禁。
  - 实测 `python3 scripts/scans/swift6-mode-scan.py` 在仓库根直接运行报错：`.../scripts/scans/ImageGallery is not a directory`（默认路径假设与当前目录布局不一致）。
  - 多份契约测试直接切 Swift 源码文本（如 `test_web_extension_contracts.py` 扫描函数体）。
- **影响范围**：维护者日常验证路径、重构同步成本。
- **风险**：过期的一次性脚本与失效扫描器让人误以为"还有一层检查"；未接入的扫描器无回归保护，逐渐腐烂；源码文本契约在拆分高频发生期不断需要人工同步。
- **改进建议**
  - 给 `scripts/` 做一次"保留 / 门禁 / 归档"分类：一次性阶段脚本移到 `scripts/archive/` 或 `docs/evidence` 对应批次；保留脚本统一在 `scripts/README.md` 标注入口、参数与是否接门禁。
  - 对未接入的扫描器逐个决定"修复并接入"或"标记退役"；至少让 `swift6-mode-scan.py` 的默认参数自洽（默认从仓库根解析，失败时打印用法）。
  - 新建契约测试优先走运行时断言；确实需要文本契约的，在测试里写清"拆分或重构该文件时必须同步"的注释。

#### R-11 目录容量顶格与命名残留

- **证据**
  - 4 个目录已达到 15 个 Swift 文件：`Scenes/Settings/Views`、`Scenes/MainWindow/Workspace/Shell`、`Scenes/MainWindow/Workspace/Grid`、`Domain/Models`。`check-project-layout.py` 的阈值是"超过 15"，继续加文件即触发门禁。
  - `UI/Models/Preferences`、`UI/Models/Selection` 现只放平台映射扩展（`AppearanceMode+ColorScheme`、`FontScale+DynamicType`、`AccentColor+Color`、`PhotoColorLabelPresentation+AppKit` 等），与模型层迁出后的命名不再一致。
- **影响范围**：后续新增文件的落位、目录可发现性。
- **风险**：目录顶格导致"要么改预算、要么随手塞到最近目录"，削弱结构约束；`UI/Models` 名不副实会让新人把纯模型再放回来。
- **改进建议**
  - 对 4 个顶格目录提前规划下一层分组（例如 `Shell/Content`、`Shell/Search`、`Shell/Session` 已把 PhotosMainContent 收拢，可参照处理 `Grid` 与 `Settings/Views`）；拆分后再更新布局门禁。
  - 将 `UI/Models` 重命名为更准确的名字（如 `UI/Mappings`），或在 `ARCHITECTURE.md` 注明其"仅为平台映射扩展"的定位；下次触碰时顺手迁移。

### 低

#### R-12 重复代码 9 处，均为小段镜像，风险低但存档说明不足

- **证据**：`PhotoMetadata` 与 `PhotoMetadataSnapshot`（2 个窗口，字段镜像）、`PhotosMainContentView+Grid` 与 `NativePhotosToolbarActions`（2）、`RecycleBinViewerToolbar` 与 `ViewerToolbar`（2）、`AppleScriptCommands+AddTag` 与 `+CreateFolder`（3）。
- **影响范围**：元数据快照同步、工具栏交互、AppleScript 命令实现。
- **风险**：镜像语义一旦单向修改会出现静默不一致（尤其 AppleScript 孪生命令与工具栏 action）。
- **改进建议**：对 AppleScript 孪生命令与工具栏重复段做小范围共享 helper；对 `PhotoMetadata`/`PhotoMetadataSnapshot` 这类刻意镜像，在两侧注释或契约测试中写明"必须同步修改"，避免后来者误改成单边演进。

#### R-13 语言模式与并发配置遗留：Swift 5.9 语言模式，NativeHost 仍为 `minimal`

- **证据**：全部 target `SWIFT_VERSION = 5.9`；app、两个测试目标与 Safari 扩展为 `SWIFT_STRICT_CONCURRENCY = complete` + `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`；3 个源文件的 `NativeHost` 目标为 `minimal`。
- **影响范围**：未来 Swift 6 迁移成本；NativeHost 代码量极小（3 个 Swift 文件），实际风险低。
- **风险**：5.9 语言模式下的并发正确性依赖严格并发开关；Swift 6 工具链演进后集中迁移成本增加。
- **改进建议**：在 CI 稳定通过后评估切到 Swift 6 语言模式（先 Preview/分支验证），NativeHost 顺带统一到 `complete`；把迁移作为独立条目跟踪，不在重构提交里混做。

---

## 三、优先处理清单

| 顺序 | 事项 | 对应问题 | 为什么先做 | 验收标准 |
|---|---|---|---|---|
| 1 | 推送 `master`（或开 PR），让 CI 跑通 `build` + 全量 `ImageGalleryTests`，归档 xcresult | R-01 | 33 个提交的运行时正确性未知，是所有后续工作的前提 | CI `build` job 绿；测试结果与失败项全部有结论；最新提交 SHA 记录在审查文档 |
| 2 | 在图形会话执行一次 `scripts/run-ui-smoke.sh`，并接入发布前固定流程 | R-01、R-05 | UI 回归当前无任何执行记录 | 有环境、耗时、截图与通过/失败记录；失败项有跟踪 |
| 3 | CI 接入覆盖率采集，记录关键服务基线并设"只减不增"阈值 | R-05 | 后续重构/拆分需要定量护栏 | 每次 CI 产出覆盖率报告；关键模块阈值生效 |
| 4 | 为超大类型建立"类型级预算"门禁，并继续按所有权拆 `GridViewModel` 等 | R-02 | 类型级集中是当前最大的可维护性风险 | `engineering-health` 输出类型预算；`GridViewModel` 变量/行数显著下降且无新复杂度候选 |
| 5 | 拆前 4 个复杂度最高函数（两个缩略图生成器、转场任务、键盘分发），并加增量复杂度门禁 | R-03 | 24 分支级函数位于高频路径，缺陷概率最高 | 4 个函数退出候选列表；新增/修改函数复杂度不得高于基线 |
| 6 | 在首个候选提交上跑 `release.yml` dry-run，执行发布清单 §4.2 | R-06 | 发布专属能力（沙盒/书签/AppleScript）未验证是交付级风险 | dry-run 成功并留档；§4.2 三项 Release 手工验证有记录 |
| 7 | 把 warnings-as-errors 写入工程配置；测试计划补多语言配置；建立跳过项台账 | R-05、R-06 | 低成本、收益直接的配置补齐 | 本机构建遇告警失败；测试计划含 `en`；11 处跳过项均有说明与复核周期 |
| 8 | 规范债"触碰即偿还"：基线只减不增；CI 对改动文件跑 `swift-format lint --strict` | R-07 | 防止双轨制长期固化，且成本可控 | 基线文件数随迭代下降；改动文件格式检查进 CI |
| 9 | 治理 `scripts/` 与扫描器（归档一次性脚本、修复或退役未接入扫描器） | R-10 | 减少"看似有检查"的误导与重构同步成本 | `scripts/README.md` 标注清晰；无默认参数即报错的残留扫描器 |
| 10 | 仓库卫生：清理 `tmp_pack_*`；把审查记录纳入 git；更新 `HANDOFF.md` 指向；规划证据资产预算 | R-08、R-09 | 长期健康与协作成本 | 无 git 垃圾文件；审查记录在仓库内可检索；HANDOFF 不再引用过期提交号 |
| 11 | 评估 `Domain`/`Core` 抽为本地 SPM 包的可行性（先做技术验证） | R-04 | 收益大但改动面大，放在运行时验证稳定之后 | 有一份可行性结论与分步方案，不直接大改 |
| 12 | 低风险收尾：重复片段说明/小提取、目录顶格规划、`UI/Models` 命名、Swift 6 迁移评估 | R-11、R-12、R-13 | 不影响当前交付节奏 | 各自小提交完成，门禁保持全绿 |

---

## 四、已确认的健康基线（应保持）

- **分层越界清零**：`layer-exceptions.json` 与 metadata 均为空对象；`layer-boundaries` 对 577 个文件检查通过（0 edge / 0 symbol）。
- **文件体量受控**：超 400 行文件 0，`size-budgets.json` 为空；577 文件 / 63,845 行；`bug-scan` 0 findings（0 HIGH / 0 MED / 0 LOW，0 豁免）。
- **契约与门禁**：`scripts/tests` 158 项通过；`run-static-analysis.py` 22 项 gate 全绿（含 extension-access、document-headers、comment-style、layer-boundaries、project-layout、tracked-asset-budget、docs-links、private-accessor、log-privacy、i18n、localization-catalog）；`release-gate.rb` 11/11。
- **关键事务失败路径有专门测试**：`RecycleBinServiceIntegrationTests` 覆盖暂存失败、保存失败回滚、恢复/清理失败上报与 `purgeAll` 保存失败；`BackupFileFailureTests` / `LibraryBackupServiceTests` 覆盖损坏包、空间不足、取消与恢复原子性；`ImportOperationJournalTests` 覆盖孤儿删除、引用保留与目录不可读；`LibraryRestoreTransactionTests` / `RestoreStartupSafetyTests` 覆盖恢复事务。
- **工程配置现代化**：`project.pbxproj` 使用 `objectVersion = 77` 与 8 个文件系统同步组（新增文件无需手改工程文件）；4 个主要 target 统一 `complete + MainActor`；单一 `Localizable.xcstrings` 文案源；SwiftData schema 版本快照策略有文档与契约测试。
- **协作基线**：本地仅 `master` 一条主线；3 个快照提交已用 `archive/*` 附注标签留档；`CONTRIBUTING.md` 增加 Branch model 小节；审查/健康/迁移策略文档齐备。

---

## 五、审查限制

- 本轮为只读审查，未运行 `xcodebuild build-for-testing` 与运行时 Swift 测试；运行时测试结论引用前序记录（本机测试运行器无法启动测试会话）。
- 未连接远端执行 `git fetch/ls-remote`，`origin` 状态基于本地远端跟踪引用（`origin/HEAD` 仍指向旧分支，`master` 领先 33 个提交）。
- 覆盖率、UI 测试稳定性、Release 实机行为等需在具备 CI 或图形会话的环境中进一步确认；本报告已将其列为待验证项而非既成事实。


---

## 落地状态（截至 2027-01-02）

| 条目 | 状态 | 结果与依据 |
|---|---|---|
| R-01 运行时验证闭环 | 关闭 | `master` 已推送并 CI 全绿（run 53278103711 等）；双语言 `ImageGalleryTests` 每次 push 执行，`docs/quality/runtime-verification-log.md` 记录全部 run；托管 runner 的完整 UI 套件实跑后确认不可作门禁（run 53256993902）；2027-01-02 在 Terminal.app 交互式图形会话执行 `scripts/run-ui-smoke.sh`：首轮 8 个用例通过但暴露脚本在 bash 3.2 下的变量解析缺陷（`587fff99` 修复并加契约测试），修复后重跑对 `c608d1e2` 在 `Simplified Chinese` / `English` 两配置各 8 用例全部通过（16 test runs 0 failed） |
| R-02 超大类型 | 关闭 | 类型预算 `size-budgets.json` 三项全空；6 个千行级类型与 GridViewModel 再拆协作对象后均降至预算内 |
| R-03 高复杂度函数 | 关闭 | `DocumentThumbnailGenerator.image`、`VideoThumbnailGenerator.image`、`startFlightTask`、`handlePhotoKeyboardEvent` 拆分；`scripts/check-complexity.py` + `complexity-budgets.json` 86→84→83→70 只减不增（`cfcd1431` 移除 `membershipMenu`；2027-01-02 Services 层格式化后拆分 `clean`、`createBackup`、`hasPendingChanges` 等并移除 12 条预算） |
| R-04 模块边界 / SPM | 评估完成（暂不拆分） | 2027-01-02 产出 [SPM 模块化可行性评估](../architecture/spm-modularization-assessment.md)：现状 5 目标单 app 模块、584 文件约 6.5 万行；建议先归位 Domain/Core/Features 的 14 个边界渗漏文件并以 import 方向静态契约替代编译期边界，出现构建时长/团队规模/复用收益信号后再按 Domain→UI→Services→FeatureUI 分阶段迁移 |
| R-05 测试反馈体系 | 部分关闭 | 覆盖率基线 + `ImageGallery.app` 下限门禁（40.59% / 容差 1pp）、跳过台账、中英双配置测试计划、测试文案参数化已落地；UI 常态执行与大测试文件拆分未完成 |
| R-06 发布姿态 | 部分关闭 | 工程配置三目标 Debug/Release 均开启 warnings-as-errors；Release 干跑与 §4.2 手工验证受 Developer ID 凭据阻塞，仍需签名版人工确认 |
| R-07 规范债 | 进行中 | 增量格式门禁修复浅克隆空跑后真实执行（触碰即偿还）；注释基线 584 / 554 / 188 / 213 写入 engineering-health；2027-01-02 晚偿还 ViewModels 层（554→349）、夜偿还 Services 层（349→305，含中文注释 165→149、缺文件头 211→183），复杂度候选 82→70；其余存量在 Features、Scenes 等层继续按偿还流程收敛 |
| R-08 仓库体积 | 部分关闭 | `tmp_pack_*` 已清；`check-tracked-asset-budget.py` 读数 640 个 ≥256KB 资产、357.8 MB（预算 420 MB），证据冻结策略不变 |
| R-09 文档时效 | 本轮关闭 | 两份基础质量审查已迁入 `docs/reviews/` 并在索引登记；`HANDOFF.md` 改为当前状态指针；CHANGELOG 分卷暂不做 |
| R-10 工具脚本治理 | 部分关闭 | `swift6-mode-scan.py` 默认路径修复并有契约断言；该启发式扫描器未接入静态门禁，Swift 6 语言模式启用后只作历史参考（其 124 项 HIGH 多为误报）；其余未接入扫描器的归档/接入评估待做 |
| R-11 目录顶格 / UI/Models 命名 | 未动 | 待下次触碰相关目录时处理 |
| R-12 重复代码 | 未动 | 重复窗口保持低位，暂不处理 |
| R-13 语言模式与 NativeHost 并发 | 关闭 | 2027-01-02 将 5 个 Swift 目标的 10 个配置切到 Swift 6 语言模式，NativeHost 严格并发 `minimal`→`complete`，契约测试锁定配置；Xcode 26.6 CI 暴露的 2 处 `Binding` 闭包转换 IRGen 崩溃已用等价闭包字面量绕过，`membershipMenu` 拆出 helper 后复杂度预算 84→83；最终 CI run 53299886949 全绿。详见 [Swift 6 语言模式迁移记录](../quality/swift6-language-mode.md) |
