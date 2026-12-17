---
id: AUDIT-HEALTH
title: 工程健康度与长期可维护性
type: audit
status: accepted
version: 1.0
created: 2026-12-13
updated: 2026-12-13
scope: Phase 18.6
---

# 工程健康度与长期可维护性

2026-12-13 · Phase 18.6 · [主计划](../plans/master-plan.md)唯一维护执行状态。以证据判定，未测不计作通过。数据丢失、严重并发错误或构建失败阻止交付。

## 01 版本基线

原 HEAD a6adba36，233 个删除、83 个修改和 425 个未跟踪路径，原索引为空。两份本机恢复包 SHA-256 通过，治理后快照与工作文件逐项比对 1,435 个路径、内容、类型及执行位。排除本机配置、缓存与外层恢复资料。应用和测试 6bc86e96、文档与工具 42caf46d 已在当前分支本地提交，无远端推送。正式提交与治理后独立快照的树对象同为 09484639c7c662d4d0c6b2f3a0b0bc2b7a498faa。恢复时独立检出对应版本，保留当前工作区。

独立检出 42caf46d，运行 Xcode 的 ImageGalleryTests，1,313 通过、1 跳过。将 UI 测试包的 14 个非隐藏夹具按文件名与源目录逐字节比较，全部一致。后续代码与测试恢复点为 4e59f92d。旧提交仅作独立验证，不能覆盖用户工作区。

## 02 架构与依赖

在仓库根运行 `python3 scripts/engineering-health.py`，加 `--root` 可指定旧版本独立检出。仅统计应用 Swift，行数包括注释和空行。模块按目录识别，扩展按顶层类型名汇总，属性含计算属性。词法匹配可能遗漏多行声明、同名符号与动态调用，不能证明真实调用环或死代码。

| 指标 | 42caf46d | 4e59f92d |
|---|---|---|
| 文件 / 行 | 493 / 54,999 | 495 / 55,027 |
| 超过 400 行的文件 | 11 | 11 |
| 复杂度候选函数 / 重复窗口 | 87 / 77 | 87 / 77 |
| Core、Services、UI 指向 Presentation 的符号数，按边累计 | 4 | 0 |

当前 App 17、Core 42、Data 3、Domain 21、Features 76、Presentation 68、Scenes 120、Services 44、UI 104。DefaultTimeSource 和 ThumbnailCacheQuality 的持久化定义移至 Core，文案与图标移至 UI。ExportProgress 由 UI 反馈模型提供。保留原 rawValue 和默认值。

| 核心类型 | 片段 / 行 / 属性候选 | 改动边界 |
|---|---|---|
| GridViewModel | 23 / 2,634 / 125 | 选择、批处理和撤销相互关联，优先以事务测试隔离 |
| Copy | 34 / 2,130 / 872 | 集中文案，保留跨语言查询入口 |
| PhotosMainContentView | 8 / 1,316 / 45 | 组合图库和共享转场，调试标识仅供测试 |
| ContentViewModel | 16 / 1,186 / 26 | 协调子模型，避免添加第二份选择状态 |

Domain 与 Presentation 仍有双向类型引用。SmartFolder 编码 FilterState，直接迁移前需要旧筛选 JSON 样本。PhotoOrientation 调用 Services 的 LibraryBackupActivity，写入受备份互斥保护，拆出协调层前应覆盖并发备份与旋转。两处均为单 target 内的后续架构风险。

## 03 代码审查

采用[代码规范](../standards/code-style.md)。importURLs 的 383 行、54 个分支、8 层嵌套与 purgeSelectedIDs 的 224 行、32 个分支优先复核补偿顺序。PhotoRelinkingService.commit 有 9 个参数，将来可按文件身份和导入策略归组。重复候选按跨文件连续 8 个有效行、合计至少 220 字符匹配，重叠窗口不能相加为缺陷数。PhotoMetadata 和快照镜像保留独立生命周期。菜单 selector、设置窗口标题栏的字符串类名和 DEBUG 测试入口均有动态调用，保留并通过窗口测试复验，AppKit 内部类名仍有跨系统兼容风险。

## 04 编译与运行诊断

基线 Debug 的 25 个源码位置外另有 3 个测试宏展开诊断，旧 Release 日志有 17 个源码位置，按配置统计，不跨配置相加。首轮严格构建暴露测试宏问题并失败，失效结果不计验收。修复恢复测试的冗余 try、Markdown 表格枚举隔离、缩略图档位、悬停闭包捕获、主运行循环计时器、测试通知与 URL 键、调试字符串和工具栏弃用尺寸。构建失败时按退出码跳过依赖测试，不能凭产物目录判定成功。

上次完整 UI 日志有 71 次视图更新期间修改状态、165 次工具栏尺寸弃用和 5 次优先级诊断。共享转场矩形延后到主队列，合并同轮布局，忽略重复及已脱离窗口的视图。AIFF、窄窗口、共享转场 5 项定向通过。优先级提示曾出现在多相簿、搜索和标签场景，仅凭框架提示无法归因到具体调用。AppIntents 缺少依赖的元数据提示单列，不计作 Swift 源码告警。

## 05 数据与生命周期

| 范围 | 核对结果与回归依据 |
|---|---|
| 导入、移动、重命名 | ImageImporter 单项保存失败清理复制品和新模型。ContentViewModelBatchTests 覆盖目录归属、同名避让、扩展名和撤销。重命名持久化完成后才注册撤销。 |
| 引用与删除 | PhotoRelinkingService 独立上下文复查路径与文件身份，保存后再发布。RecycleBinService 先暂存文件。FileOperationRecoveryJournalTests 覆盖已提交清理、未提交恢复及拒绝外部路径。 |
| 备份、恢复、迁移 | BackupFileFailureTests 检查不可读目录及验证后变动。LibraryRestoreTransactionTests 检查损坏日志、未确认安装回滚与已提交清理。保持 V8 无旧库迁移阶段，未承诺支持更早的库。 |
| 窗口与选择 | 跨窗口发布通过 LibraryMutationPublication，ContentViewModelSelectionTests 与媒体切换测试保护选择和过期通知。观察者需随上下文释放。 |
| 资源回收 | 恢复和重连的安全作用域访问由 defer 配对释放。播放器停止时推进代次、停文件监听、取消 seek 并清空当前项。计时器弱引用宿主，宿主消失后失效。未做长期泄漏分析。 |

## 06 重构与回归

先处理并发和 UI 更新时序，再拆分有失败路径测试的播放器。loadAndMonitor 将文件可读性、替换检测与双监听安装交给 installFileMonitors，原方法从 95 行降到 64 行，失败仍统一走 stop。knownDuration 保留未知时长下的实际进度，滑块单独限制临时范围。新增测试覆盖非有限值、零、负数、极短时长，以及视图异步发布、合并、去重、卸载。未将文件导入或永久删除拆成多个提交步骤，避免改变补偿顺序。

## 07–08 文档与入口

[文档规范](../standards/documentation.md)管理字段、状态与八类模板。[迁移对照](../standards/naming.md)覆盖主计划、设计总册和候选设计系统。Phase 18 仍为现行设计，候选参数需分别验证。历史报告保留原始结论，链接指向当前入口。检查入口为 scripts/check_documents.py、document-status-audit.py 和 check-docs-links.py。

## 09 测试有效性

行为测试验证失败恢复和状态切换，源码契约防止入口与结构退化，窗口截图用于人工复核视觉效果。契约测试无法代替实际键盘焦点和数据恢复，截图无法证明撤销与持久化。现有 [分级验证](../standards/quality-gates.md)与 CI 共用静态检查和 Swift 严格编译。CI 的 UI 仍需显式触发，本机验收与远端运行分开记录。

## 10 验收证据

- 独立 Quick 验收 accept-20261213-185631 通过。124 项 Python 自测、23 份文档头、四组浏览器脚本通过。另跑 `python3 scripts/tests/native_host_runtime_test.py`，33 项通过。
- ig186-b 严格测试构建通过。单元、集成和性能测试 1,316 项，1,315 通过、0 失败、1 跳过。含 10 项性能基线，覆盖 5k、20k、50k 重算及 12、24、48 MP 解码等。测试宿主无法稳定读取 Time Machine 排除属性，需在签名发布版人工复验。
- 发布限制仍由 NP-805 跟踪。本轮未使用真实用户图库做破坏性演练，未执行正式签名、公证或远端 CI。
- ig186-b 的 UI 用时 41 分 52 秒，166 项通过，无失败或跳过。FullKeyboardAudioPlaybackUITest 和 FullKeyboardVideoPlaybackUITest 的 test_tabAndSpace 均通过。Release 构建与 11 项本地发布检查通过。Debug 和 Release 的 Swift 诊断为零，另有 6 次 AppIntents 元数据提取提示。
- UI 复测中，状态更新和工具栏尺寸诊断均降至零。仍有 5 条线程优先级提示，复现于 MultiAlbumUITest、SearchSuggestionTest、SearchTest 和 TagTest 两例，集中在文本框、菜单和编辑命令交互。日志未定位到业务调用栈。按性能风险保留，后续复测以 Thread Performance Checker 调用栈区分宿主与应用，出现可复现卡顿时优先处理。
- 前一次严格构建因宏诊断失败，脚本仍尝试使用不完整产物，且运行中修改脚本导致旧进程结尾解析失败。该次结果作废。修复后独立运行 ig186-b，并用模拟失败构建与残留目录验证两个测试阶段都会跳过。

最终 Quick 复验 accept-20261213-223029 通过，包含新增失败构建保护在内共 125 项 Python 自测。切换任务后再次检查 739 个相对链接、23 份文档头和唯一进行中任务，全部通过。

## 验收结论

EH-001 至 EH-040 的工程交付条件已满足。保留上述性能风险、签名复验和跨层依赖待办。验收当时从 NP-1906 第 1 批 01 主图库接续。当前设计进度以[主计划](../plans/master-plan.md)和[正式窗口证据](../evidence/phase19/README.md)为准。
