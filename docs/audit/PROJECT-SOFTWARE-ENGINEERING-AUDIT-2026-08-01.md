# ImageGallery 全面软件工程审计

> 审计日期：2026-08-01
> 审计基线：`36849d2012130bf70aabdac8f18afe03808e2131`
> 分支：`codex/worktree-consolidated-2026-07-20`
> 审计性质：只读检查、验证与报告；未修改运行时代码、数据模型、产品行为或核心架构。

## 1. 结论先行

ImageGallery 已经不是一个需要“推倒重来”的项目。当前工程具备清楚的窗口组合根、分层后的 ViewModel、版本化 SwiftData 模型、文件事务与恢复日志、较完整的自动化测试和发布门禁。单元测试、Release 构建、静态分析与发布门禁均通过，Viewer、侧边栏、框选、窗口生命周期、视觉基线和性能基线等核心路径也通过了本轮 UI 回归。

但当前基线还不能直接视为发布候选，原因有三项 P0：

1. 图库缩略图右键菜单入口发生稳定回归，导致“收藏/评分”“调整日期与时间”“加入相簿”等共享动作无法通过当前自动化路径触达；48 项 UI 测试有 3 项失败，独立复跑仍为 3/3 失败。
2. 发布工作流把 `workflow_dispatch.dry_run` 直接插入持有 Apple 凭据的 shell 脚本，存在命令注入边界。
3. 发布工作流把 Git tag 名直接插入多个 shell 命令；Git 允许包含命令替换语法的合法 tag 名，风险最终到达 notarization 凭据步骤。

总体判断：**继续渐进式重构，辅以少量“模块内部局部重写”；不建议全局重写，也不建议替换 SwiftUI + AppKit + SwiftData 的现有核心架构。**

最适合局部重写的不是业务模型，而是三处边界：

- 原生网格的输入事件与右键菜单路由层；保留网格布局、选择模型、滚动恢复和外部接口。
- 托管图库文件的路径授权/约束层；把导入、重命名、回收站、恢复日志统一到同一套“托管根目录不变量”。
- 设置页的图库维护协调层；把面板、备份、恢复、退出和反馈从 View 中移出，但不改变设置界面和持久化格式。

## 2. 审计范围与方法

本轮覆盖：

- 343 个生产 Swift 文件，约 31,050 行生产代码。
- 115 个单元测试 Swift 文件、20 个 UI 测试 Swift 文件，约 18,695 行测试代码。
- SwiftUI/AppKit 视图、窗口与命令、ViewModel、SwiftData V1–V4、导入、缩略图、文件恢复、备份恢复、回收站、AppleScript、设置、性能工具、CI、签名与发布配置。
- 当前构建产物和当前运行截图；视觉证据见本文第 11 节。

采用的方法：

- 仓库结构、依赖方向、状态所有权和大文件职责审查。
- Swift 严格并发构建、Xcode 静态分析、项目自有静态分析、Release 构建与发布门禁。
- 完整单元测试与完整 UI 测试，失败项在全新 DerivedData 中定向复跑。
- 对 707 个纳入安全范围的文件进行三分区安全审查、集中验证和攻击路径分析。
- 复核已存在的 50k Release 性能证据；本轮没有重新制造 50k fixture，因此相关数字属于 2026-07-29 的继承证据，而非本轮重新测量。

限制：

- 未执行真实 Apple 凭据、上传、notarization 或 GitHub Release。
- 未对用户真实图库执行破坏性试验。
- 两个依赖签名沙箱行为的安全候选项保留为待验证，不在本轮强行定性。
- Time Machine 包含属性在 Xcode host 下不可靠，对应测试按设计跳过，仍需签名 Release 手工验收。

## 3. 工程健康度评分

这些分数用于表达相对成熟度，不是统计学质量指标。

| 维度 | 评价 | 依据 |
|---|---:|---|
| 功能正确性 | 7.6 / 10 | 单元测试全绿；核心 UI 大部分通过，但缩略图右键菜单稳定失败并影响三个真实动作入口 |
| 代码质量 | 8.0 / 10 | 静态分析 0 新问题、职责拆分已有成效；仍有一个 1,519 行原生网格巨型文件和若干重复全量查询 |
| 软件架构 | 8.1 / 10 | 组合根、窗口级状态、ViewModel/Service/Domain 边界总体合理；设置维护逻辑和部分文件事务边界仍泄漏到 View/MainActor |
| 性能 | 7.4 / 10 | 50k 指标通过，但物理内存与 RSS 只剩较小余量，根 `@Query` 全量物化和重复清理算法限制继续扩展 |
| 安全性 | 6.2 / 10 | 沙箱、Hardened Runtime、恢复校验和无第三方运行时依赖是优点；CI 有 2 项高风险，文件路径不变量尚未统一 |
| 稳定性 | 8.4 / 10 | 事务补偿、日志恢复、备份校验、迁移和窗口隔离成熟；初始化吞错与任务所有权仍有边角风险 |
| 用户体验 | 7.9 / 10 | 主界面、Viewer、设置页和辅助功能视觉整体统一；右键菜单回归是明显交互断点，超宽窗口密度仍不理想 |
| 可维护性 | 7.4 / 10 | 测试量和文档量优秀；巨型 AppKit 文件、设置协调、遗留设置键和计划状态漂移增加长期认知成本 |

综合判断约为 **7.7 / 10：成熟的预发布工程，但仍有明确的发布阻断项和下一阶段结构债务。**

## 4. 验证结果

| 检查 | 结果 | 说明 |
|---|---|---|
| 工作区基线 | 通过 | 审计开始时工作区干净；本轮仅新增审计报告及证据 |
| 项目静态分析脚本 | 通过 | 343 个 Swift 文件，0 个新增静态问题，国际化和字符串目录检查均为 0 |
| Xcode Analyze | 通过 | `ANALYZE SUCCEEDED` |
| Release 构建 | 通过但有警告 | 发现 2 个 Swift 严格并发警告，见 P1-06 |
| 单元测试 | 955 通过 / 1 跳过 / 0 失败 | 共 956 项；跳过项为 Time Machine 包含属性的 host 环境限制 |
| 完整 UI 测试 | 45 通过 / 3 失败 | 共 48 项；失败均与原生缩略图右键菜单入口相关 |
| 失败项独立复跑 | 0 通过 / 3 失败 | 全新 DerivedData，证明不是一次性测试噪声 |
| Release gate | 8 / 8 通过 | 工程配置、隐私清单、签名与发布配置等现有门禁通过 |
| 安全专项 | 12 项有效发现 | 高 2、中 4、低 6；另有 2 项等待签名沙箱试验 |

冷启动 UI 性能基线本轮测得：ApplicationLaunch 平均约 **0.666 秒**，相对标准差约 **2.53%**；该数值来自测试夹具环境，只能用于回归比较，不能等同于 50k 真实图库启动时间。

## 5. 优先级总览

### P0：发布前阻断

| ID | 问题 | 影响 | 建议 |
|---|---|---|---|
| P0-01 | 原生缩略图右键菜单没有可靠从命中的子视图取得菜单 | 收藏、评分、日期调整、加入相簿等入口失效；3 项 UI 测试稳定失败 | 只重写网格的菜单命中/路由层；让 item 根视图及实际可命中子视图共享同一 provider，补充真实右键和键盘菜单测试 |
| P0-02 | `dry_run` 工作流输入直接进入 notarization shell | 有工作流分派权限者可在持有 Apple 凭据的步骤执行 shell 语法 | 改为布尔/choice；通过 `env` 传入并严格比较允许值；缩小凭据所在步骤 |
| P0-03 | Git tag 名直接进入 release shell | 可推送特制 tag 的协作者可能在 notarization 步骤执行命令并接触凭据 | 先把 tag 作为环境数据传入，验证严格版本格式，再用于文件名；禁止表达式直接出现在 shell 源码中 |

### P1：下一批高价值整改

| ID | 问题 | 影响 | 建议 |
|---|---|---|---|
| P1-01 | 删除和恢复没有统一证明路径属于托管 `Photos/` | 显式恢复恶意备份后，永久删除或启动恢复可能移动/删除沙箱可访问的非图库文件 | 在 `PhotoStorage` 建立 canonical、no-symlink、regular-file、managed-root 不变量；所有破坏性入口统一调用 |
| P1-02 | 导入仅按扩展名收集，ImageIO 解析失败后仍可落库 | 无效文件形成持久脏数据，并反复进入预览/元数据解析路径 | 提炼一个内容验证器；在复制、hash、元数据和插入前拒绝无法解码或类型不匹配的文件 |
| P1-03 | 缺失原片重新定位不验证替换文件内容 | 任意文件可被复制并登记为照片原片 | 与导入共用同一内容验证器，并限制 `NSOpenPanel.allowedContentTypes` |
| P1-04 | 重复图清理对每个组重复全量读取相簿关系和元数据 | 算法接近 `O(重复组数 × 全库关系数)`，大库可能明显卡顿 | 一次按目标 photo IDs 查询或一次构建局部索引；把纯计算移出 MainActor，提交阶段保持短小 |
| P1-05 | 永久删除在 MainActor 上全量 fetch 后内存过滤并同步移动文件 | 大批量回收站操作可能阻塞 UI，且扩大内存峰值 | 使用谓词限定 IDs，后台准备/文件阶段 + MainActor 最小提交阶段；保持现有日志和回滚顺序 |
| P1-06 | Release 构建仍有 2 个 Swift 6 并发警告 | 未来升级 Swift 6 language mode 时将变成错误，也提示潜在数据竞争 | 处理 `DuplicateCleanupService` 泛型 key path 的 Sendable 边界；把 `PermanentDeletionError` 文案访问显式收口到 MainActor 或注入值 |
| P1-07 | 根视图一次性 `@Query` 所有照片、元数据和相簿关系 | 50k 已通过但内存余量小，NP-1204 之后新增派生状态容易触顶 | 保留 Photos 式全库语义，但逐步改为轻量身份快照、按需关系索引和局部查询，不急于引入用户可见分页 |
| P1-08 | 备份验证没有 manifest、条目数、总字节、深度和单文件上限 | 恶意或损坏备份可造成大量内存和 I/O 消耗 | 为格式定义版本化上限，先检查再解码/遍历，并把长耗时验证移出 MainActor |
| P1-09 | 第三方 Release action 使用可变 `@v2` 且拥有 `contents: write` | 上游 tag/账户被接管时可替换代码并修改 Release | 固定到审查过的完整 commit SHA，并把 token 权限和暴露时间缩到最小 |

### P2：结构、体验与长期维护

| ID | 问题 | 影响 | 建议 |
|---|---|---|---|
| P2-01 | `NativePhotosCollectionGrid.swift` 达 1,519 行，混合 bridge、layout、cell、menu、drag/drop、marquee、keyboard | 任一输入修复都容易误伤滚动、选择或布局 | 按桥接、协调器、布局、cell 呈现、输入路由拆文件；先加 characterization tests，再移动职责 |
| P2-02 | 设置页直接拥有 Save/OpenPanel、备份 Task、恢复调度、退出和 Finder 操作 | 视图难以隔离测试，状态生命周期分散 | 新增窗口级 `LibraryMaintenanceCoordinator`；View 只绑定状态和发送意图，保持现有 UI/文案不变 |
| P2-03 | `PhotoStorage` 初始化用 `try?` 忽略目录创建失败 | 只读磁盘、权限和磁盘错误会延后到不相关操作才暴露 | 初始化返回可诊断结果，或保存初始化错误供统一 storage banner 呈现 |
| P2-04 | model context 缺失时导入任务直接返回，已展示的进度不清理 | 依赖断连状态下 UI 会永久显示导入中 | 在失败分支按 operation token 清理进度并呈现内部状态错误 |
| P2-05 | 主窗口生命周期停止项不含正在进行的导入任务 | 关闭窗口后导入是否继续缺少明确所有权契约 | 明确“应用级后台导入”或“窗口级导入”；按选择补幂等取消和测试，不让其处于隐式状态 |
| P2-06 | 多处 unified log 把完整路径、搜索文本和异常内容标记为 public | 支持日志可能包含用户名、目录、查询和用户内容 | 用户派生值默认 private；公开稳定 ID/计数；完整内容只进入用户主动导出的支持包 |
| P2-07 | 超宽窗口使用固定列数后留下大面积空白，单图场景视觉重心偏左 | 保住列数稳定性，但牺牲宽屏信息密度与平衡 | 不恢复自动变列；允许显式“适合窗口”动作或在列数不变时优化容器对齐/最大内容宽度 |
| P2-08 | 设置窗口视觉一致但画布明显高于内容，顶部 tab 区占用较大 | 产生“内容少、窗口空”的感觉，降低原生设置页紧凑度 | 保持三页固定窗口尺寸，统一压缩顶部和底部留白；不要恢复标签切换时自适应高度 |
| P2-09 | `UserDefault.swift` 包装器无生产使用，若干设置键只剩迁移/备份而不驱动行为 | 增加错误的功能暗示和维护面积 | 建立设置键清单，标记 active/legacy/reserved；确认兼容期限后再单独清理，不能直接删除 |
| P2-10 | NP 计划摘要与任务表对 NP-1204 状态不一致 | 项目记录不能作为单一事实来源 | 由同一状态表生成摘要，或至少增加文档校验；当前应统一为一个状态 |

### P3：可排期清理

| ID | 问题 | 建议 |
|---|---|---|
| P3-01 | 性能录制脚本使用共享 `/private/tmp` 固定路径 | 改为调用者私有的 `mktemp -d` 目录并验证文件所有者/类型 |
| P3-02 | Release entitlement 关闭 library validation，但未找到插件或外部未签名库需求 | 先在签名构建中移除并跑 AppleScript、启动、更新和 notarization smoke；验证通过后正式删除 entitlement |
| P3-03 | Time Machine 包含属性只能手工验收 | 将签名 Release 手工检查纳入版本发布清单，并保存命令输出证据 |

## 6. 功能正确性审查

### 已确认稳定的核心路径

- Viewer 打开、方向键导航、Escape/返回、缩略图位置恢复。
- Viewer 继承图库侧边栏显示/隐藏状态，系统侧边栏按钮可用。
- 图库框选、键盘选择、删除、Undo、搜索焦点与文本编辑快捷键。
- 设置窗口与主窗口生命周期隔离，三个设置页反复切换时窗口 frame 稳定。
- 最近删除的恢复、永久删除和清空确认。
- 菜单命令、关闭最后窗口后重新打开、`⌘M`、`⌘N` 和系统 Services 菜单。
- 备份/恢复入口、图库健康检查、重复图复核流程。
- 简体中文及支持语言的主场景和命令启动 smoke。

### 已确认功能回归：右键菜单

三个失败分别停在：

- `ImportTest.swift:78`：找不到“调整日期与时间…”；
- `ImportTest.swift:59`：右键菜单完整动作集合超时；
- `MultiAlbumUITest.swift:47`：找不到“加入相簿”。

源代码把 `menuProvider` 设置在 `NativePhotoCollectionItemView`，但单元格真正接收鼠标的缩略图 canvas、图片视图和其他子视图没有同样的菜单入口。两轮测试均显示右击事件已成功发送到照片 cell，但随后 AX 树中没有出现上下文菜单。因此更符合 AppKit 命中链问题，而非菜单项文案变化或偶发 fixture 延迟。

修复时不要重写整个网格，也不要把 SwiftUI `.contextMenu` 重新叠在 AppKit collection 上。应让实际 hit view 的 `menu(for:)` 明确转发到 item provider，或为 item subtree 建立统一菜单承载，并验证：

- 单选和多选；
- 图片区域、文件名区域、空白 padding 区域；
- Control-click、右键、键盘菜单；
- 菜单弹出前的选择归一化；
- 菜单关闭后焦点和滚动位置不变。

## 7. 架构与代码质量审查

### 当前架构值得保留的部分

- `ContentView` 已是薄组合视图，窗口模式、modifier、数据同步、actions 和 sheets 分离到邻近模块。
- `ContentViewModel` 作为窗口 facade，拥有 `GridViewModel`、`ImportViewModel`、共享设置和窗口级 navigation/lifecycle/feedback/availability 状态，符合 macOS 多窗口资源所有权。
- 依赖从组合根通过窄 closure/结构体注入，视图没有引入新的全局 Store。
- Grid 缓存和 import session 已归组为非观察状态，避免不必要的 SwiftUI invalidation。
- SwiftData V1–V4 迁移策略、备份 schema 兼容和恢复前验证是成体系的，而不是临时脚本。
- 文件重命名、导入和永久删除采用 journal + staging + compensating transaction，失败时尽量恢复本批次而不回滚无关 UI 编辑。
- 运行时无第三方依赖，降低了供应链、二进制兼容和调试复杂度。

### 主要架构债务

`NativePhotosCollectionGrid.swift` 是最明显的局部单体。它同时包含 SwiftUI representable、diffable data source/coordinator、自定义布局与列数策略、滚动恢复、collection item、图像加载、徽标、右键菜单、拖放、文件拖出、框选和键盘焦点。当前右键菜单回归正说明输入边界与 cell 呈现耦合过深。

设置页的问题不是“界面一定要重写”，而是业务协调仍在 View 内。`LibraryBackupSettingsSection` 直接保存 SwiftData、打开系统面板、获取安全作用域、启动 detached task、更新进度、调度恢复并退出应用。继续增加图库维护功能后，这会迅速演变为难以测试的状态机。

此外，`UserSettings` 的字段级 `didSet`、长初始化迁移和遗留键已经进入“需要清单管理”的阶段。现在立即删除会破坏备份/迁移兼容；正确做法是先建立生命周期状态，再按版本淘汰。

## 8. 性能与稳定性审查

### 已有性能证据

2026-07-29 的 NP-902.2 固定 50k Release 证据显示：

| 指标 | 结果 | 预算 |
|---|---:|---:|
| Photo identity snapshot 累计 | 13.760 ms | 120 ms |
| Grid data map 累计 | 53.596 ms | 80 ms |
| Visible photo derivation 最大 | 81.483 ms | 130 ms |
| Physical footprint | 562.39 MiB | < 600 MiB |
| RSS | 896.34 MiB | < 950 MiB |

这些指标全部通过，但内存距离预算只有约 37.6 MiB physical / 53.7 MiB RSS。它说明当前 50k 能运行，不代表可以无成本叠加 Compare、批量 inspector、地图、OCR 索引和非破坏性编辑状态。

### 性能风险排序

1. `DuplicateCleanupService.merge` 对每个重复组分别 fetch 全部相簿关系和全部元数据，是最清晰的增长型热点。
2. `RecycleBinService.purgeAll` 为选中 IDs fetch 全部 Photo/Metadata 后再过滤，并在 MainActor 上编排文件移动。
3. 根 `ContentView` 同时保有所有 Photo、Folder、Tag、SmartFolder、PhotoMetadata 和 PhotoAlbumMembership；任何 identity snapshot 或关系重建都可能推高峰值。
4. `FileOperationRecoveryJournal.photo(id:)` 每条恢复记录 fetch 全部 Photo 再查找，启动恢复在日志条目多时近似 `O(日志条目 × 图库规模)`。

### 稳定性优点

- 数据库启动失败不会删除用户 store。
- 文件事务在数据库保存前使用 staging，保存失败会反向恢复。
- 导入 operation ID 防止旧任务覆盖新任务，取消后不发布旧结果。
- UI 测试使用独立 storage root/defaults suite，不触碰用户真实图库。
- 备份检查校验 schema、路径、文件大小、hash 和额外文件；恢复使用替换目录并保留回滚路径。

### 稳定性边角问题

- `PhotoStorage` 初始化忽略创建目录错误，导致错误反馈延迟。
- import 的 model context 缺失分支没有清理进度。
- 生命周期 `stopAll()` 只取消 toast、可用性扫描和目录监控，没有定义 import task 的窗口退出语义。
- 发布构建仍有两项并发警告；虽然 Swift 5.9 + complete checking 仍能编译，但不应长期带入 Swift 6。

## 9. 安全性审查

完整安全报告见 [SECURITY-SCAN.md](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/SECURITY-SCAN.md)，机器可读发现见 [security-findings.json](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/security-findings.json)。

### 有效发现摘要

| 严重度 | 数量 | 内容 |
|---|---:|---|
| High | 2 | `dry_run` shell 注入；Git tag shell 注入 |
| Medium | 4 | 删除恢复目的地未约束；永久删除信任恢复路径；重命名恢复只校验 sibling；可变 Release action 获得写权限 |
| Low | 6 | 导入内容验证、relink 内容验证、备份资源上限、公开日志、共享临时文件、关闭 library validation |

### 待签名沙箱验证的两项

- 批量导出直接使用恢复得到的 `Photo.filename` 作为路径组件；源代码缺少 `..`/分隔符和最终目的地 containment，但实际能否越出用户选择的 Powerbox 目录需安全的签名沙箱试验。
- 文件夹导入递归会跟随 symlink；源代码不要求解析后的 child 留在选定 root 下，但沙箱 extension 是否允许越出 root 需安全的签名试验。

这两项当前不能当作已证实漏洞，也不能从清单中删除。建议建立无破坏 sentinel 测试并在签名 Debug/Release 两种构建运行。

### 安全基线优点

- 应用沙箱、Hardened Runtime、隐私清单和签名/notarization 流程均已建立。
- 没有网络客户端/监听器，也没有运行时第三方 package。
- 备份恢复显式校验版本、hash、大小、路径和额外文件。
- journaling 和 staging 显著降低了正常故障下的数据破坏风险。

## 10. 用户体验审查

### 当前达到的水平

- 图库、Viewer、侧边栏和 toolbar 已使用统一深灰主内容背景，视觉连续性明显改善。
- Viewer 返回、侧边栏继承、Inspector、窗口标题和 toolbar 替换都有自动化覆盖。
- 设置页三类信息架构清晰：通用负责界面与默认行为，图库负责位置/备份/诊断，查看负责缩略图呈现。
- 设置页标签切换 frame 稳定，避免了此前高度反弹。
- 深色、浅色、增加对比度、减少动态效果均有视觉基线；控件仍以系统字体、颜色和可访问性语义为主。

### 仍需打磨的体验问题

- P0 右键菜单回归破坏 macOS 最核心的直接操作习惯，其优先级高于继续增加新功能。
- 固定列数解决了侧边栏/窗口缩放时跳列，但在宽屏且照片少时产生大面积空白；应通过显式适配动作或内容对齐解决，不能重新引入自动跳列。
- 设置页三页高度一致是正确方向，但当前内容结束后仍有较大空区，header + tab 区也偏高。建议只收紧垂直节奏，不再恢复动态窗口高度。
- Library 页中“创建备份/恢复备份”“检查图库/打开日志目录”同排时权重接近；后续可让常规、安全动作更明确，危险或重启型动作保持次级且有确认。
- 当前示例网格在导入完成 banner 显示时遮挡部分缩略图底部；在真实照片密度高时应检查 banner 与滚动内容安全区。

## 11. 当前视觉证据

### 图库与 Viewer

![图库当前基线](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/library-default.png)

![Viewer 当前基线](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/viewer.png)

![Viewer Inspector 当前基线](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/viewer-inspector.png)

### 设置页

![设置-通用](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/settings-general.png)

![设置-图库](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/settings-library.png)

![设置-查看](evidence/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01/settings-viewing.png)

## 12. 重构还是局部重写

### 不建议全局重写

全局重写的收益不足以覆盖风险：

- 现有 956 项单元测试和 48 项 UI 测试固化了大量窗口、菜单、恢复、迁移和交互语义。
- SwiftUI 与 AppKit 的边界已经解决了框选、键盘、拖放、稳定列数和滚动恢复等难题；换技术路线会重新引入已经解决过的回归。
- SwiftData schema 和备份兼容已经版本化；重写数据层会显著扩大用户数据风险。
- 当前问题集中在少量边界和热点，不是所有模块同时失控。

### 建议的局部重写边界

| 模块 | 策略 | 保留 | 替换/重写 |
|---|---|---|---|
| Native Grid | 先 characterization，再内部拆分 | 外部 `NSViewRepresentable` 契约、选择状态、列数策略、滚动恢复 | input/menu routing、cell subtree 的事件承载；随后拆文件 |
| Managed File Boundary | 新增集中式组件 | 现有 journal、staging、事务顺序、错误文案 | scattered path checks，统一为 canonical managed-root policy |
| Settings Maintenance | 提取 coordinator | 现有三页 UI、文案、UserDefaults/backup 格式 | 面板、Task、进度、恢复调度、退出与反馈状态机 |
| Duplicate Cleanup | 算法级重构 | 用户选择 keeper、合并规则、事务与反馈 | 全量重复 fetch，改为一次局部索引/限定查询 |

因此建议可以概括为：**约 80% 继续重构，约 20% 在清晰边界内局部重写，0% 全局推倒。**

## 13. 建议执行路线

### 第一批：发布阻断与安全边界

1. 修复右键菜单命中链，定向 UI 3/3 通过后再跑完整 UI 48/48。
2. 修复 release `dry_run` 与 tag shell 注入；为允许版本格式增加脚本级测试。
3. pin 第三方 release action 到 commit SHA。
4. 新增 `ManagedPhotoPathPolicy`（名称可调整），先接入永久删除与恢复日志。
5. 关闭 Swift 6 并发警告。

退出标准：单元测试 0 失败、UI 0 失败、Release 0 并发警告、安全高风险清零、release gate 8/8。

### 第二批：输入、性能与任务所有权

1. 导入/relink 共用内容验证器。
2. 备份验证增加资源上限。
3. DuplicateCleanup 和 RecycleBin 使用限定查询与短 MainActor 提交。
4. 明确 import task 是应用级还是窗口级资源，并补关闭窗口测试。
5. 修复 storage 初始化错误和 model context 缺失反馈。

退出标准：50k 固定 fixture 重新跑预算，内存不得比 2026-07-29 基线上升超过既定预算；取消、恢复和错误反馈测试全部通过。

### 第三批：可维护性与体验收紧

1. 拆分 `NativePhotosCollectionGrid.swift`，只移动职责，不改变行为。
2. 提取 `LibraryMaintenanceCoordinator`。
3. 建立 Settings key 生命周期表，处理 unused wrapper 和 legacy keys。
4. 收紧设置页纵向节奏，改善宽屏少图场景，但保持固定列数和固定设置窗口 frame。
5. 统一 NP-1204 状态并增加文档一致性检查。

退出标准：大文件职责可被单独测试；视觉基线和辅助功能矩阵不回退；设计总册、执行计划与实际状态一致。

## 14. 最终判断

ImageGallery 的主架构是合理且可持续的，已经具备继续产品化的工程基础。当前最危险的决定不是“继续重构”，而是因为看到几个大文件就进行全局重写；那会放弃现有测试、事务和 macOS 行为积累。

正确方向是：

- 先关闭 3 个 P0，恢复可发布基线；
- 再把文件路径、输入验证和主线程重活三个边界收口；
- 最后拆分 Native Grid 与 Settings Maintenance，提高继续推进 NP-1204–NP-1209 时的承载力。

在完成第一批前，不建议领取新的大功能；在完成第一、第二批后，项目适合继续渐进增加功能，无需整体重写。
