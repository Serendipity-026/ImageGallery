# ImageGallery 项目全面审计报告

审计日期：2026-07-13

审计对象：当前工作区（包含审计开始前已存在、尚未提交的修改）

审计方式：源码审阅、配置与文档核对、静态脚本、Debug 构建、全量单元测试、最小语义复现
限制：本轮不修改业务代码；未连接分发证书/公证账号；未启动会清理本机默认数据的 UI 测试；未执行 Instruments 采样。

## 0. 项目理解摘要

ImageGallery 是一款 macOS 15.5+ 原生图片管理应用，使用 Swift 5.9、SwiftUI、SwiftData 与少量 AppKit。导入流程会把外部图片复制到应用的 `Application Support/ImageGallery/Photos` 托管目录，再由 SwiftData 保存 `Photo`、`Folder`、`Tag`、`SmartFolder` 等元数据。主要功能包括图库/列表/时间线浏览、筛选排序、多选批处理、回收站、评分标签、批量重命名、旋转、标注、导出、书签目录、AppleScript/URL Scheme，以及缓存和预取。

代码采用按 `App / Scenes / Presentation / Domain / Services / Core / UI` 分层的单体架构。状态主要由 SwiftUI `@Query`、`@Observable` ViewModel 和 SwiftData `ModelContext` 驱动；`ContentView` 取得全量模型集合后同步到 `GridViewModel` 的派生缓存，文件系统操作则由 `PhotoStorage`、`ImageImporter`、`RecycleBinService` 等服务完成。项目通过 Xcode project/scheme 构建，GitHub Actions 负责构建、测试与发布，没有第三方 Swift 包依赖。

整体判断：功能面和测试资产已经较丰富，模块拆分与并发约束有明显工程投入；但数据保护策略、文件系统与数据库的一致性、历史 schema 的真实性、CI 覆盖和发布脚本存在高风险缺口。项目适合渐进式修复，不适合推倒重写。

## 1. 项目概况

| 项目 | 审计结论 |
|---|---|
| 技术栈 | Swift 5.9、SwiftUI、SwiftData、AppKit、Observation、XCTest/Swift Testing、Xcode 26.5 SDK |
| 运行环境 | macOS 15.5+；App Sandbox 与 Hardened Runtime 已开启 |
| 规模 | 291 个生产 Swift 文件、84 个单元测试 Swift 文件、11 个 UI 测试 Swift 文件；生产代码约 2.18 万行 |
| 数据模型 | 当前运行 schema 为 V2：`Photo / Folder / Tag / SmartFolder` |
| 数据所有权 | 原图复制到应用托管目录；SwiftData 保存元数据和关系；部分设置使用 UserDefaults/security-scoped bookmark |
| 架构 | 分层单体 + MVVM/Observable 状态模型；单窗口是当前明确约束 |
| 依赖 | 未发现第三方 Swift 源依赖，供应链攻击面较小 |
| 构建发布 | `xcodebuild`；GitHub Actions build/test/UI test/release；DMG/ZIP + Apple notarization |
| 成熟度 | 功能与局部工程化中等偏上；数据可靠性、迁移和发布门禁未达到可靠图库产品应有水平 |

### 核心数据与状态流

```mermaid
flowchart LR
  A["Finder / Open Panel / Drop / AppleScript"] --> B["ImageImporter 收集与校验"]
  B --> C["复制原图到 Application Support/Photos"]
  C --> D["创建 Photo 等 SwiftData 模型"]
  D --> E["ContentView 的全量 @Query"]
  E --> F["GridViewModel 派生缓存"]
  F --> G["图库 / 列表 / 时间线 / 详情"]
  G --> H["重命名、旋转、标签、评分、回收站、导出"]
  H --> C
  H --> D
```

风险主要发生在图中同时改动 C（文件）和 D（数据库）的操作：当前没有统一的提交、回滚或恢复协议。

## 2. 执行结果

### 2.1 已执行

| 检查 | 结果 | 证据/说明 |
|---|---|---|
| Debug 构建 | 成功 | `xcodebuild ... CODE_SIGNING_ALLOWED=NO build`，arm64，macOS SDK 26.5 |
| 全量单元测试 | 未全部通过 | 共 784 项：1 failed、2 skipped；退出码 65 |
| 失败用例 | 已定位 | `SecurityScopedBookmarkTests.swift:85` 将 `/private/var/...` 与 `/var/...` 直接比较，属于路径规范化测试缺陷 |
| 性能基线测试 | 未实际测量 | 2 项需显式环境开关，默认 skip；当前 CI 也没有强制性能门禁 |
| UI 测试编译 | 成功 | 随测试构建完成 |
| UI 测试运行 | 主动未执行 | `BaseUITestCase.swift:36-48` 与应用启动代码会删除默认 SwiftData store 和托管图片，可能破坏本机现有数据 |
| 应用 GUI 启动 | 未执行 | 为避免与上述相同的测试数据清理风险；Debug build 已证明可编译链接 |
| `bug-scan.py --check` | 通过 | 0 finding，但未发现本报告中的多项语义问题，不能替代编译与测试 |
| `release-gate.rb` | 通过 | 8/8；但它只检查发布脚本文本特征，未执行脚本语义，漏掉 TEAM 提取错误 |
| SwiftUI builder lint | 通过 | 未发现其覆盖范围内的 builder 结构问题 |
| Swift 6 mode scan | 有告警但退出 0 | HIGH 4 / MEDIUM 1 / LOW 20；主要为 `@unchecked Sendable` 审阅提示 |
| access scan | 有告警但退出 0 | HIGH 12 / MEDIUM 34 / LOW 7；多项被真实编译证明为误报 |
| TODO/FIXME/HACK/弃用关键字 | 18 处 | 多为历史说明/兼容代码；未把关键字本身当作缺陷 |

单元测试结果包：`/tmp/ImageGalleryAuditDerivedData/Logs/Test/Test-ImageGallery-2026.07.13_19-01-07-+0800.xcresult`。

### 2.2 无法完全验证的部分

- 没有可公开使用的历史 V1/V2 SQLite fixture，无法做真实跨版本迁移演练。
- 没有 Apple Developer 签名证书、公证 secrets 和独立发布仓库环境，无法完成 Release archive/notarization；以脚本静态与最小 shell 复现代替。
- 未执行 SwiftUI Instruments、Time Profiler、Allocations，因此大图库卡顿属于代码证据充分但尚未 trace 的“高概率”结论。
- 未对损坏磁盘、只读目录、磁盘写满等故障做系统级注入；相关结论以明确异常分支为证据。

## 3. 问题汇总表

成本口径：S ≤ 1 人日，M = 2–5 人日，L = 1–2 周，XL > 2 周（含设计、测试和迁移验证）。

| 编号 | 优先级 | 置信度 | 问题标题 | 位置 | 触发条件与实际影响 | 根本原因与修复建议 | 成本 | 立即处理 |
|---|---|---|---|---|---|---|---|---|
| IG-001 | P0 | 已确认 | 托管原图目录被排除在 Time Machine 备份之外 | `ImageGallery/Services/PhotoStorage.swift:42-50` | 用户导入后删除外部源文件，再遇到磁盘/设备故障；应用唯一托管副本无法从 Time Machine 恢复，可能永久丢图 | 把“原图”和“可再生缓存”混为同一备份策略。立即取消 Photos 目录 `isExcludedFromBackup`，只排除 thumbnail/cache；增加资源值回归测试和升级修复逻辑 | S | 是 |
| IG-002 | P0 | 已确认 | 数据库打开失败时自动重置为空库，备份失败也继续 | `ImageGallery/App/ImageGalleryApp.swift:48-109` | schema、权限、磁盘、WAL 或暂时 I/O 问题导致首次打开失败；代码移动旧 store 后立刻创建空库，备份失败时仍清 WAL/SHM，用户看到空图库 | 恢复策略“先破坏后诊断”。改为 fail-closed 恢复界面：只读/退出/选择备份；三件套先复制并校验，再经用户确认重建；保留自动恢复日志和一键还原 | M-L | 是 |
| IG-003 | P1 | 已确认 | 文件移动和 SwiftData 保存不是原子操作，保存失败结果被忽略 | `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Rename.swift:91-167`、`ImageGallery/Core/Logging/SwiftDataLogging.swift:14-28` | 重命名文件成功、数据库 save 失败；崩溃或重启后数据库仍指向旧路径，文件成为“丢失”，后续 save 还可能提交残留内存状态 | `saveWithLog` 为 `@discardableResult` 且调用方不补偿。建立文件+数据库 operation journal/补偿事务：准备目标、移动、保存；保存失败立即移动回并 `rollback()`；返回结构化结果 | M-L | 是 |
| IG-004 | P1 | 已确认 | 导入复制成功、数据库保存失败时遗留孤儿文件和未回滚模型 | `ImageImporter+Import.swift:83-147` | 磁盘/SwiftData save 失败；文件已复制，插入对象仍留在 context，既可能占空间也可能被后续无关 save 意外提交 | 两阶段操作无 rollback。记录本批成功复制 URL 和插入对象；任一数据库失败时删除文件、删除/rollback 模型；最好按批次 journal 支持崩溃恢复 | M | 是 |
| IG-005 | P1 | 已确认 | 取消导入无效，重复启动可让多个导入并发争用同一上下文 | `ImportViewModel+Core.swift:133-169`、`ImageImporter+Import.swift:72-153` | 导入中取消或从菜单/拖放/AppleScript 再次导入；UI 很快显示已取消，但复制和 save 循环继续；旧任务完成还会清除新任务句柄 | 内层循环无 `Task.checkCancellation()`，启动前也无串行化/拒绝策略。为每一阶段添加取消点，取消时清理本批；用 actor/状态机保证单次导入，并以 operation ID 隔离进度回调 | M | 是 |
| IG-006 | P1 | 已确认 | 批量重命名允许路径分隔符和 `..`，可越出目标目录 | `BatchRenameTemplate.swift:15-95`、`GridViewModel+Rename.swift:61-67`、`GridViewModel+Export.swift:42-52` | 模板生成 `../escaped`、含 `/` 或绝对/控制字符；标准化后文件可被移动到 Photos 目录外，导出也可能越出用户所选目录 | 只拼接字符串，不做 basename/后代路径校验。拒绝分隔符、`.`/`..`、NUL/控制字符和空名称；对 standardized/symlink-resolved URL 做 descendant 校验；加恶意模板测试 | S-M | 是 |
| IG-007 | P1 | 高概率 | 无 EXIF orientation 的照片旋转后无法撤销；有损格式存在重编码退化风险 | `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Operations.swift:85-138`、`ImageGallery/Domain/Stats/PhotoOrientation.swift:74-125` | `orientation == nil` 的照片执行 Undo 时快照被 `compactMap` 丢弃，文件保持旋转（已确认）；JPEG/HEIC 多次重写可能累积质量损失，但尚未做像素/质量对比 | 用 optional 作为“无快照”哨兵，且把显示变换做成源文件重写。快照必须保留 `.up` 语义；优先非破坏性 orientation/编辑记录；增加格式质量对比验证 | M-L | 是 |
| IG-008 | P1 | 高概率 | 根视图全量查询并在 MainActor 每次构建全量快照，大图库会出现广泛失效和卡顿 | `ContentView.swift:18-21`、`MainWindowGridCacheSync.swift:57-136` | 1–5 万照片、标签较多或频繁元数据更新；每次根更新重新遍历全部 Photo，并为每张照片排序 tag UUID，增加首屏、滚动和编辑延迟 | UI 根节点承担数据库全集和派生索引。引入分页/谓词查询、稳定 revision 增量同步；将大 blob 与列表模型分离。用 10k/50k fixture + SwiftUI Instruments/Time Profiler 验证 body 次数、主线程耗时和 hitch | L-XL | 否，先量化后分步 |
| IG-009 | P2 | 高概率 | 磁盘缩略图缓存只写不读，存在无收益写放大 | `ImageGallery/Core/Cache/ImageLoader.swift:36-75`、`ImageGallery/Core/Cache/ThumbnailRequestPipeline.swift:52-89`、`ImageGallery/Core/Cache/DiskThumbnailCache.swift:25-35` | 生产路径未调用 `DiskThumbnailCache.image`（事实已确认）；内存 miss 后仍 PNG 编码写盘，缓存上限 2GB，但实际 CPU/磁盘影响尚未量化 | 缓存管线接线不完整。要么在解码前做磁盘 read-through，要么暂时移除写入；增加命中率、写放大、冷启动读取和 trim 指标后再确定性能优先级 | M | 否，先测量 |
| IG-010 | P1 | 已确认 | CI 硬编码旧测试类列表，未运行完整测试目标 | `.github/workflows/test.yml:123-196` | 新增或改名测试类后未手动更新 workflow；这些测试永远不进 CI。本轮本地失败的 bookmark 测试即可能被漏掉 | CI 与测试发现机制重复维护。改为 `-only-testing:ImageGalleryTests` 或完整 scheme test；仅对明确昂贵/不稳定测试用 test plan 分组，并在 CI 校验 test 数不倒退 | S-M | 是 |
| IG-011 | P1 | 已确认 | Release workflow 团队 ID 提取错误，dry-run 仍会发布产物 | `.github/workflows/release.yml:47-82,120-147` | 发布 tag/手动 dry run；sed 表达式删除匹配而非输出捕获组，合法值会变成 `;`；dry-run 只跳过公证但仍创建 GitHub Release | 发布脚本缺少可执行的自测和安全条件。sed 改为 `\1` 或从 xcconfig 可靠读取并校验 `^[A-Z0-9]{10}$`；Release step 增加 `if: dry_run != true`；补 keychain password/`-k` 并让 tag 发布依赖完整测试 | S-M | 是 |
| IG-012 | P1 | 已确认 | UI 测试使用生产 bundle ID，双重删除默认数据库并清理托管原图 | `ImageGalleryUITests/BaseUITestCase.swift:32-70`、`ImageGallery/App/ImageGalleryApp.swift:38-45`、`ImageGallery/App/AppDelegate+Lifecycle.swift:27-35` | 开发者在已有本地图库的机器运行 UI tests；init 在打开容器前删 store，AppDelegate 又可能在容器已打开后删除 SQLite 文件，tearDown 还删除 Photos 下图片 | 测试没有独立容器，且 destructive flag 在两个生命周期重复实现。给 UI test 使用独立 bundle ID/App Group 或注入临时 store 与 PhotoStorage root；只在单一、打开句柄前的测试引导路径初始化 | M | 是 |
| IG-013 | P1 | 高概率 | 历史 VersionedSchema 引用当前模型类型，历史 schema 没有被冻结 | `UI/Models/ImageGallerySchema.swift:20-40` | `Photo` 等当前模型字段变化后，从真实旧 store 升级；V1/V2 checksum/布局随当前类型漂移，无法保证历史迁移可重现 | 版本枚举共享当前 `Photo.self`。每个历史 schema 应定义独立、不可变的 model 类型，建立真实 V1 fixture 到最新版的迁移测试；在此之前禁止自动重置掩盖迁移失败 | L | 是 |
| IG-014 | P1 | 已确认 | 回收站服务不返回逐项结果，UI 对失败仍报全部成功并注册全部 Undo | `RecycleBinService.swift:31-85`、`GridViewModel+Trash.swift:15-90`、`GridViewModel+BatchOps.swift:38-63` | 某些文件权限/移动/save 失败；选择被清空、toast 显示全部成功、Undo 包含未执行项；empty trash 逐项保存还会留下部分完成状态 | `Void` API 丢失成功/失败信息。返回 `{succeeded, failed, rollbackState}`，UI 只统计成功项并保留失败选择；批量 purge 使用明确的 partial-success UX 或事务批次 | M | 是 |
| IG-015 | P2 | 已确认 | AppleScript open 写入 URL 字符串，但消费端只接受 UUID | `AppleScriptCommands+Open.swift:54-60`、`ContentViewModel+Startup.swift:23-42` | Finder/AppleScript 用 open command 打开图片；`absoluteString` 无法通过 UUID 初始化，值被清除，操作无效 | producer/consumer 契约不一致。定义 typed PendingNavigationPayload；open 按标准化文件 URL 查询，select 按 UUID；覆盖冷启动、热启动、过滤状态测试 | S-M | 是 |
| IG-016 | P2 | 已确认 | 同批导入不会互相去重 | `ImageImporter+Dedup.swift:43-99` | 一次选择两个内容完全相同但名称不同的文件；二者 hash 都只与数据库现存集合比较，都会被导入 | 缺少 `seenInCurrentBatch`。遍历时成功接受一个 hash 后立即加入集合；hash 读取失败应给出可见警告而不是默认当作新文件 | S | 否 |
| IG-017 | P2 | 已确认 | 安全书签测试对 `/var` 与 `/private/var` 直接作路径比较 | `ImageGalleryTests/SecurityScopedBookmarkTests.swift:72-86` | macOS 临时目录经符号链接/规范化返回不同拼写；全量单测失败 | 测试比较字符串而非文件身份。双方使用 `resolvingSymlinksInPath().standardizedFileURL`，或比较 file resource identifier | S | 是 |
| IG-018 | P2 | 已确认 | 多语言资源存在，但多个新界面仍硬编码简体中文 | `PhotosThumbnailContextMenu.swift:9-13`、`PhotosLibraryGrid.swift:129-131`、`FilterPanelView.swift:35-113`、`ZoomablePhotoView.swift:215-251` | 英文或繁体中文系统使用菜单、筛选、缩放和无障碍功能；界面混用简体中文 | 静态 i18n 脚本覆盖范围落后于目录重构。迁移到 String Catalog，扩展扫描到所有 `Text/Button/Menu/accessibilityLabel/help` 字面量，增加英文 UI smoke | M | 否 |
| IG-019 | P2 | 已确认 | POSIX signal handler 执行大量非 async-signal-safe Swift/Foundation 操作 | `Core/Logging/CrashReporter.swift:25-47,84-116` | SIGABRT/SIGSEGV 等崩溃时；分配内存、锁、DateFormatter、FileManager、callStackSymbols 和日志可能再次崩溃或死锁，导致报告丢失 | 把 NSException 与 signal 路径分开；signal handler 仅用预打开 fd + `write(2)` 写固定结构，或采用系统 crash report/MetricKit；下次启动再符号化 | M | 否 |
| IG-020 | P2 | 高概率 | PhotoStorage 的删除/移动未验证 URL 属于托管根目录 | `Services/PhotoStorage.swift:71-103` | 数据库被损坏/手动修改，或上游路径拼接已越界；回收、恢复、删除可能作用于 sandbox 内其他文件 | 服务层信任调用者。所有破坏性入口统一做 standardized + symlink-resolved descendant check，并拒绝 root 本身；写单元测试覆盖 `..` 与 symlink | S-M | 是 |
| IG-021 | P2 | 待验证 | `disable-library-validation` 可能是不必要的 Hardened Runtime 降级 | `ImageGallery/ImageGallery.entitlements:11-14` | 分发构建加载代码时；该 entitlement 放宽库验证，而项目无第三方动态库，注释所述 AppleScript 需求缺少可执行证据 | 在签名 Release 上移除 entitlement，回归 AppleScript dictionary、脚本命令和 notarization；若确需保留，补 ADR 与最小证明 | S-M | 否 |
| IG-022 | P2 | 已确认 | 自制静态扫描器可报告 HIGH 仍返回 0，且关键扫描未进入 CI | `scripts/swift6-mode-scan.py`、`scripts/access-scan.py`、`.github/workflows/test.yml` | 扫描出现严重项或误报；流水线仍为绿色，团队无法区分 gate 与信息报告 | 输出等级与进程状态/CI 契约不一致。明确 advisory 与 gate；gate 对未豁免 HIGH 非零退出，误报先基于 AST/编译器诊断修正；保存报告 artifact | M | 否 |
| IG-023 | P2 | 已确认 | README/架构文档与当前代码、测试规模和 schema 明显不一致 | `README.md:19-20,59-63,154-166`、`ARCHITECTURE.md:54,294-315`、实际 `ImageGallerySchema.swift` | 新开发者按文档理解 V3、1800+ 测试和目录规模；排错、迁移与发布决策建立在错误事实之上 | 文档按版本流水账追加而缺少可验证真相源。由脚本生成文件/测试计数；架构正文只描述当前状态，历史移 CHANGELOG；CI 校验 schema 文档标识 | M | 否 |
| IG-024 | P3 | 已确认 | Open Recent 记录所有输入，而非成功导入文件 | `ImageImporter+Import.swift:155-158` | 输入含不支持格式、重复项或失败文件；系统最近项目出现打不开/未导入条目 | 使用 `allFiles` 而非 `importedURLs`。只记录成功项，或明确记录用户打开过但未导入的来源 | S | 否 |
| IG-025 | P3 | 已确认 | 日志以 public 级别记录绝对路径、搜索词和模型标识 | `ImageImporter+Import.swift:36-39,99`、`SecurityScopedBookmark.swift:37`、`AppleScriptCommands+Search.swift:42` | 用户共享 Console/诊断日志；文件名、目录结构、搜索内容可泄露隐私 | 将用户数据标记 `.private(mask: .hash)`，仅保留统计数和错误码；提供显式 opt-in 诊断模式 | S-M | 否 |
| IG-026 | P1 | 已确认 | Undo 合并丢弃前序反向操作，部分操作的 Redo 永远为空 | `ImageGallery/Core/Undo/ImageGalleryUndoManager+Actions.swift:28-47,67-88` | 同一 coalesce ID 在 1 秒内连续执行 rename/move/rate/rotate；代码删除上一 entry，只保留最后一次闭包，⌘Z 无法撤销整组。通过 `registerUndoOnly` 注册的操作在撤销后按 ⌘⇧Z 也不执行任何恢复 | “合并”仅覆盖 entry，没有组合 undo/redo。按顺序组合闭包：Undo 逆序执行整组、Redo 正序执行整组；`registerUndoOnly` 必须接收真实 redo，若业务不支持则 UI 不应宣称支持 Redo；补连续操作状态机测试 | M | 是 |

## 4. 最严重的十个问题

按用户数据和发布风险排序，而非修改难度：

1. **IG-001：原图不进 Time Machine。** 这违反图库应用最基本的数据保全预期，且影响的是不可再生内容。
2. **IG-002：store 打不开即自动重置。** 暂时性故障可能被转化成空图库，备份失败分支尤其危险。
3. **IG-003：文件移动与数据库保存不一致。** 重命名/批量操作失败后可产生数据库指向不存在路径的状态。
4. **IG-012：UI 测试直接删除默认图库。** 测试基础设施本身能破坏开发者真实数据，应先隔离再扩大 E2E 覆盖。
5. **IG-006：重命名路径穿越。** 用户输入可让文件越出托管/导出目标目录，破坏文件组织边界。
6. **IG-004：导入失败无补偿。** 孤儿文件和 context 残留会长期累积，并可能被后续 save 意外提交。
7. **IG-005：取消和并发导入状态机失效。** UI 状态、进度、文件复制和数据库提交可能互相错位。
8. **IG-013：历史 schema 未冻结。** 项目声称迁移已验证，但代码无法证明真实旧库可稳定升级，且 IG-002 会掩盖失败。
9. **IG-007：旋转撤销丢状态并有损重编码。** 用户明确执行 Undo 仍可能无法恢复，属于可见的数据质量问题。
10. **IG-026：Undo 合并会丢操作。** 当前逻辑把“合并”实现成覆盖，连续操作后的撤销无法回到合并前状态，部分操作的 Redo 还是空操作。

IG-008/009 是重要性能问题，但在没有 Instruments 数据前不应凌驾于已确认的数据风险。

## 5. 分领域审计结论

### 5.1 功能正确性与稳定性

- 核心失败模式不是普通空值，而是“文件已成功、数据库失败”或反向顺序造成的跨资源不一致。应建立统一 operation result、补偿和恢复 journal，而不是继续在各 ViewModel 的 catch 中零散修补。
- 导入取消、重复启动、回收站部分失败、AppleScript open、旋转撤销均有可定位的语义缺陷。
- 多处错误会写日志，但 UI 仍显示成功。日志不能替代调用方得到失败结果，也不能替代 `ModelContext.rollback()`。
- 未发现无限网络重试：项目基本无网络功能。未发现 SQL/命令注入或不安全反序列化入口。

### 5.2 架构评价

**优点**

- 分层目录与职责大体清楚，App/Scene/ViewModel/Domain/Service/Core 的依赖方向比典型小型 SwiftUI 项目更可控。
- 大量纯函数、筛选/布局/选择数学和 domain snapshot 易于单测。
- 图片解码主要移出主线程；预取使用有限并发任务组；缓存有内存压力处理和容量上限。
- `@Observable` 子模型、弱反向引用和 focused actions 减少了早期单一巨型控制器的观察扩散。
- 单窗口约束明确；在当前规模下不必机械引入多模块 Clean Architecture。

**主要限制**

- 文件系统与 SwiftData 是两个事实源，却没有一致性协议、operation ID、journal 或启动修复器。
- 根视图持有全量查询并构造全量派生快照，数据规模增大后视图失效面过大。
- 历史 schema 与当前模型耦合，恢复策略又会自动重置，使迁移错误难以被安全发现。
- 测试、CI、文档和发布脚本各维护一份“项目事实”，已经发生明显漂移。

**重构判断**

| 范围 | 建议 |
|---|---|
| PhotoStorage 备份属性、路径校验、bookmark 测试 | 局部修复 |
| 导入/重命名/回收站 operation result 与补偿 | 渐进式重构，先覆盖最高风险操作 |
| SwiftData schema 与启动恢复 | 定向重设计；不是重写整个数据层 |
| 根查询和 grid snapshot | 先 Instruments 建基线，再渐进分页/增量化 |
| 缩略图缓存 | 局部接线修复；无需重写图片管线 |
| Scene/View/ViewModel 现有目录分层 | 继续保留 |
| 整个应用 | 不建议重新开发；没有必须整体重写的模块 |

### 5.3 代码质量与可维护性

- 实际最大生产文件约 400 行，未发现必须因体积重写的“上帝对象”；职责风险主要来自状态和副作用跨文件扩散，而非单文件行数。
- `@discardableResult saveWithLog`、`try?` 与 `Void` service API 是会造成真实问题的接口设计，应优先改。
- `ImageImporter` 声明了可注入 `storage`，但导入实现直接使用 `PhotoStorage.shared`，降低了隔离测试能力；应统一依赖入口。
- 扫描出的魔法数字、图标 token 等大多属于一致性/样式债务，没有证据表明会造成严重故障，不应与数据问题同级。
- 历史版本号注释密集、重复注释和 ARCHITECTURE 版本流水账增加阅读成本，但宜在功能风险稳定后整理。

### 5.4 性能与资源管理

- 已确认磁盘缩略图缓存只有写路径，无生产读路径；这是可直接修复和测量的写放大。
- 全量 `@Query` + MainActor 全量 snapshot 是大图库扩展瓶颈。验证方法：Release 构建导入 10k/50k 轻量 fixture，记录首屏、切换筛选、批量评分和滚动时 SwiftUI body 次数、主线程 p95、hitch、峰值内存。
- `Photo.markupData` 与列表模型同对象加载，标注数据增长后可能加剧内存压力；需通过 Allocations/SwiftData fault 行为验证后再决定外置 blob，当前标为架构观察而非独立漏洞。
- 未发现明显未注销的长期 observer；AppDelegate 保存 token 并在生命周期结束释放。预取并发是有界的，不应按扫描器提示误判为“不受控并发”。

### 5.5 安全与隐私

- 未发现硬编码 Token/密钥、网络请求注入、SQL 注入、shell 命令注入、WKWebView 脚本注入或第三方依赖 CVE 面。
- 真实安全边界集中在本地文件路径：批量重命名/导出和破坏性存储 API 都需要 descendant 验证。
- `disable-library-validation` 属于待验证的防御降级，不应在没有签名运行证据时直接宣称为可利用漏洞。
- public 日志可能泄露路径与搜索词，风险较低但修复成本小。

### 5.6 依赖、工程配置与发布

- 零第三方 Swift 依赖是明显优点；不存在“为了更新而更新”的依赖工作。
- App Sandbox、Hardened Runtime、严格并发检查已开启；基础配置方向正确。
- CI 测试类清单、README 测试数、schema 文档和真实源码不同步。
- Release workflow 的 shell 逻辑和 dry-run 条件需要在任何 v1.0 分发前修复，并应在隔离仓库/草稿 Release 上演练。

### 5.7 用户体验

- 有 toast、空状态、进度、Undo 和回收站等完整反馈框架，这是值得保留的基础。
- 但部分失败仍被显示为成功，取消导入只取消 UI 观感，Undo 也可能不恢复文件；“反馈存在但不可信”比没有反馈更容易造成误操作。
- 英文/繁体环境仍出现简体中文硬编码；现有 i18n scan 的成功结果不能代表整个 UI。
- 数据库恢复应给用户选择与明确备份位置，而不是启动后突然看到空库。

### 5.8 文档与可交接性

- README 已覆盖环境、构建、测试、目录、发布等主题，形式上可帮助新开发者启动。
- 但关键数字和 schema 已过时：文档声称约 113/67 文件、1800+ 测试、V3，实际为 291/84、784 discovered tests、V2。
- ARCHITECTURE 夹杂大量版本演进日志，当前架构真相难以从历史叙述中分离。建议“当前架构 + ADR + CHANGELOG”三类文档各司其职。
- 缺少面向操作者的数据恢复 runbook：store 三件套、bak 文件、原图目录和重建索引步骤需要明确。

## 6. 测试补充清单（按优先级）

1. **P0，集成：数据库恢复故障矩阵。** 真实 V1 fixture、损坏 store、缺 WAL、只读、磁盘满、备份 move/copy 失败；断言原 store 从不在无验证备份时被删除。
2. **P0，集成：托管原图备份属性。** 新装与升级后 Photos 目录可备份，只有可再生 cache 被排除。
3. **P0，集成：重命名/移动故障注入。** 分别在 file move、model save、rollback 失败时验证最终状态只有“全部旧”或“全部新”，无断链。
4. **P0，单元+集成：恶意批量命名。** `/`、`..`、绝对路径、Unicode 分隔符、控制字符、符号链接目标、同名冲突。
5. **P1，集成：导入事务与取消。** 复制后 save 失败、取消在收集/复制/hash/save 各阶段、连续启动两批、重复 progress 回调；检查无孤儿文件和 context 残留。
6. **P1，迁移：冻结 schema fixture。** 每个已发布 schema 保存不可变 fixture，执行到最新版并校验照片、关系、标注和智能文件夹。
7. **P1，文件回归：旋转与 Undo。** orientation 为 nil/1/2…8、JPEG/HEIC/PNG；比较像素方向、metadata、文件质量/尺寸和多次 Undo/Redo。
8. **P1，状态机：Undo 合并与 Redo。** 同类型连续 2–10 次 rename/move/rate/rotate，断言一次 Undo 恢复整个合并组、一次 Redo 正序重放，且新操作正确清空 redo stack。
9. **P1，服务集成：回收站 partial failure。** 多项中一项不可移动/不可删除，断言成功数、失败选择、toast 与 Undo 都准确。
10. **P1，缓存：冷/热命中和写放大。** 首次 decode 后第二次必须从 disk hit；内容/mtime 改变失效；并发请求合并；trim 后大小受控。
11. **P1，CI：完整 target discovery。** CI 运行整个 `ImageGalleryTests`，保存 xcresult，并对 discovered test count 的异常下降告警。
12. **P1，发布 E2E：隔离仓库 dry run。** 验证 TEAM ID、临时 keychain、archive/export、notary 条件和 dry-run 绝不发布。
13. **P2，UI：typed deep link/AppleScript。** 冷/热启动、当前筛选不可见、回收站图片、未知 ID、文件 URL。
14. **P2，性能：10k/50k 图库基线。** 首屏、滚动 hitch、筛选、批量评分、峰值内存、磁盘 cache hit；将阈值放入显式性能 job。
15. **P2，UI/i18n：英文与繁体 smoke。** 菜单、筛选、详情缩放、空状态、错误与 accessibility labels 不出现非目标语言硬编码。
16. **P2，恢复演练：用户 runbook。** 在副本环境实际从 `.bak-*` + Photos 恢复，并记录耗时和可理解性。

## 7. 改进路线图

### 第一阶段：立即控制数据与发布风险（建议 1–2 周）

推荐顺序：IG-012 测试隔离 → IG-001 备份属性 → IG-002 fail-closed 恢复 → IG-006/020 路径边界 → IG-003/004 最小补偿 → IG-010/011 CI 发布修复。

- 依赖：先建立独立测试存储与故障注入点，后续修复才能安全验证。
- 收益：消除永久丢图、测试误删、越界文件操作和错误发布的直接风险。
- 风险：改变恢复策略可能暴露以前被自动重置掩盖的迁移错误；必须同时提供清晰恢复 UI/runbook。

### 第二阶段：稳定性和可维护性（建议 2–4 周）

- 设计统一 `FileModelOperationResult` 和补偿模板，迁移导入、重命名、回收站、标注、评分、标签操作。
- 完成导入单任务状态机和可靠取消；修复 Undo 合并/Redo 契约、旋转快照与非破坏性编辑。
- 冻结 schema 类型，添加真实旧库 fixture；CI 改为完整 test target。
- 依赖：第一阶段测试隔离、路径保护和 recovery fixture。
- 收益：错误可恢复、UI 反馈可信、减少每个 ViewModel 自行处理异常的重复逻辑。
- 风险：事务补偿跨文件与数据库，需逐操作迁移，不能一次性改全项目。

### 第三阶段：架构优化（建议 3–6 周，先测后改）

- 为数据库/文件操作增加 operation journal 与启动一致性扫描。
- 将根全量 query 拆为分页/谓词驱动查询，用 revision 做增量缓存同步。
- 评估将 markup blob 与列表元数据分离；统一 typed navigation payload。
- 依赖：稳定数据层契约、10k/50k 基线和迁移 fixture。
- 收益：提高大图库可扩展性、崩溃恢复能力和模块可测试性。
- 风险：SwiftData 查询与 observation 行为复杂，必须保留旧路径并分阶段 A/B 验证。

### 第四阶段：性能、体验与工程化（持续）

- 接通磁盘缓存 read-through，加入 hit-rate/signpost 指标和性能 CI job。
- 清理硬编码本地化、提升错误与 partial-success 表达；修复 AppleScript/deep link。
- 精简 README/ARCHITECTURE，自动生成规模指标，补恢复和发布 runbook。
- 修正静态扫描器退出码与误报，区分 advisory/gate。
- 依赖：前三阶段的稳定行为和可观测指标。
- 收益：启动/滚动更稳定、跨语言体验一致、交接和发布更可信。
- 风险：性能阈值受 CI 硬件波动影响，应用相对基线与多次采样而非单次绝对值。

## 8. 值得保留的部分

- 当前分层单体适合项目规模，目录边界总体清楚，不需要为了“架构纯粹”拆成大量 package。
- 图片解码脱离主线程、有限并发预取、NSCache 容量与内存压力处理方向正确。
- 筛选、排序、布局、选择等纯逻辑拥有较多自动化测试，适合继续作为重构安全网。
- App Sandbox、Hardened Runtime、严格并发检查和隐私清单应保留；仅单独复核 library validation entitlement。
- 回收站 staged purge 已体现补偿意识，问题是结果契约和批量语义不足，不应整模块重写。
- `@Observable` 子模型与 focused action 的拆分降低了 UI 大对象耦合，应继续沿现有方式演进。
- 零第三方依赖降低了升级和供应链负担，无需为了抽象而引入大型库。
- 现有 toast、Undo、空状态、进度和 accessibility 基础值得保留；重点是让它们与真实操作结果一致。

## 9. 审计结论

项目不存在“整体质量差到需要重写”的证据。最合适的策略是先建立不可破坏的测试环境和数据恢复底线，再沿高风险文件/数据库操作逐步引入结构化结果、补偿和 fixture 测试，最后根据 Instruments 数据优化大图库查询与缓存。第一阶段完成前，不建议发布 v1.0 或把当前自动重置行为视为可靠恢复方案。
