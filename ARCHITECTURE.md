---
id: ARCHITECTURE-APP
title: ImageGallery 当前架构
type: architecture
status: active
version: 1.0
created: 2026-12-13
updated: 2026-12-31
scope: macOS 应用
---

# ImageGallery 当前架构

> 更新日期：2026-12-13
> 适用版本：当前工作树
> 任务与发布状态以 [`docs/plans/master-plan.md`](docs/plans/master-plan.md) 为准。

[依赖边界](docs/standards/architecture-rules.md)与[工程健康报告](docs/quality/engineering-health.md)记录检查方式和遗留风险。

本文只描述当前生产路径。版本演进、已关闭审计项和历史方案保留在 `docs/audit/`、`docs/design/` 和 `CHANGELOG.md`，不在本文重复。

## 1. 设计边界

ImageGallery 是单主窗口的 macOS 照片管理应用：

- SwiftUI 负责 Scene、状态组合、业务操作和大部分界面。
- AppKit 只用于需要桌面级交互或系统接口的窄边界，例如原生照片网格、搜索 first responder、窗口身份和分享/Finder 操作。
- SwiftData 保存 `Photo`、`Folder`、`Tag` 和 `SmartFolder`。
- 原片由 `PhotoStorage` 复制到应用托管目录；文件操作通过恢复日志与 staging 保护数据一致性。
- 应用不上传照片或遥测数据。

当前规模以 `python3 scripts/engineering-health.py` 的 `files` / `lines` 输出为唯一事实源，不在文档中维护精确数字（最近一次复核为 2026-12-31）。

模块体量由 `scripts/check-project-layout.py` 的只减不增预算守住（见[文件与目录体量预算](docs/quality/file-size-budget.md)）。

### 1.1 源码布局

`ImageGallery/ImageGallery/` 下是 9 个顶层目录。Xcode 工程使用 file-system synchronized group，**目录结构就是 Xcode 导航器分组**，新增文件不需要改 `project.pbxproj`；因此目录本身要承担可导航性，而不只是物理分类。

| 目录 | 职责 | 允许依赖 |
|---|---|---|
| `App/` | 入口、AppDelegate、启动协调、持久化启动与维护 | 全部 |
| `Scenes/` | 窗口与场景组合：`Root/`（组合、modifier 管线、focused actions）、`Workspace/`（Shell、Grid、ListTimeline、Toolbar、Sidebar）、`Settings/` | Features、Presentation、UI、Services |
| `Features/` | 可独立描述的功能：PhotoViewer、BrowserExtension、Markup、Sheets；一个功能把自己的 View、ViewModel、命令、模型放在同一目录 | Presentation、UI、Services、Domain |
| `Presentation/` | ViewModel 与状态：Content、Grid、Import、Settings | Services、Domain、Core |
| `UI/` | 设计 token、通用组件与界面模型（偏好、色标等模型的 SwiftUI/AppKit 映射）；不含业务规则、`ModelContext` 或文件操作 | Domain、Core |
| `Services/` | 系统与数据服务：导入管线、文件、恢复、备份、回收站、重链接、AppleScript、扩展桥接 | Domain、Core |
| `Core/` | 无业务的技术设施：缓存、日志、undo、性能 fixture、常量、格式化与版本读取（`AppVersion`）、文件变更闸门（`LibraryBackupActivity`、`PhotoStorageError`）与可重排文档封面注册钩子（`TypesetDocumentCoverRenderer`） | 无（Foundation / os / ImageIO 等） |
| `Domain/` | 模型与统计规则：Photo、Folder、Tag、SmartFolder，过滤、分组、形状；`Localization/` 收纳按产品域分组为嵌套命名空间的 `Copy` 文案（`Copy.Panel`、`Copy.Settings`、`Copy.Feedback` 等 13 个域，结构见 `Copy.swift`）、`Term` 术语、语言选项与操作标签，`Preferences/` 收纳外观、字体大小、强调色、导出格式、回收站保留天数与显示模式等纯偏好枚举，`Feedback/` 收纳错误契约（`AppError`、`GalleryError`、`ErrorRecovery`）、错误沉、Toast 与导出进度模型，`Selection/` 收纳色标展示名称与顺序，`Models/IconNames.swift` 收录共享图标名 | 无（Foundation / SwiftData） |
| `Data/` | SwiftData `VersionedSchema`、迁移计划与持久化边界类型（`Persistence/`） | Domain、Core（SwiftData） |

下表描述目标边界，不是对当前每个文件的背书。发现越界时优先调整归属或抽离边界类型，而不是放宽规则；`MarkupService` 的 `ModelContext` 使用已抽到 `Data/Persistence/MarkupPersistence.swift`。尚无法下沉的存量反向依赖逐条登记在 [layer-exceptions.json](scripts/layer-exceptions.json)，并在 [layer-exception-metadata.json](scripts/layer-exception-metadata.json) 附 owner、理由与复核日期；新代码零新增例外，依赖消除后同批删除对应条目。当前存量例外为零，任何新的受控方向引用都会直接让门禁失败。

### 1.2 依赖方向与目录规则

依赖单向向下：`App → Scenes → Features → Presentation → UI/Services → Domain/Core`，`Data/Persistence` 作为最底层数据定义只被 App 装配、Services 备份校验与预览引用。下层不得反向引用上层；`Domain/` 与 `Core/` 不 import SwiftUI/AppKit（图像缓存等窄例外需在代码注释写明原因）。

目录规则：

1. **一个目录只放一类东西。** `Root/` 只做组合与 modifier 管线，不写业务；`UI/` 不放 `ModelContext`、文件操作或恢复逻辑。
2. **规模复核。** 目录直接包含超过 15 个 Swift 文件、源文件超过 400 行或单个类型按片段累加超过 800 行时按职责评估；这些阈值由 [size-budgets.json](scripts/size-budgets.json) 锁定为只减不增预算，拆分后需同步收紧。优先拆分互相独立的业务，保持事务和状态所有权完整。详见[目录地图与检查](docs/architecture/directory-structure.md)与[文件、目录与类型体量预算](docs/quality/file-size-budget.md)。
3. **命名。** 同一类型的分区扩展用 `Xxx+Area.swift`；一个文件一个主要类型；Feature 内 View 与 ViewModel 成对出现，不把 ViewModel 放进 `Views/`。
4. **修改边界。** 新业务先找已有 action/ViewModel/service 边界，不在 View 内建第二份逻辑；与第 11 节一致。
5. **测试布局。** `ImageGalleryTests/` 按层与功能分组：`Support/`（测试基座与路径）、`Domain/`、`Persistence/`、`Services/`（含 `Library/`、`Imaging/`）、`Import/`、`BrowserExtension/`、`Presentation/`（含 `Content/`、`Grid/`、`Settings/`、`Viewer/`）、`UI/`（含 `Grid/`、`Chrome/`）、`Performance/`；跨层资源通过 `Support/TestPaths.swift` 解析，不按固定父目录层级拼路径。

## 2. 运行时组合

```text
ImageGalleryApp
├─ AppDelegate                         应用生命周期、URL Scheme、菜单桥接
├─ Window("ImageGallery.MainWindow")  唯一主窗口
│  └─ ContentView
│     ├─ MainWindowMode             Library / Viewer / Recycle Bin
│     ├─ PhotosMainWindowView
│     │  ├─ PhotosSidebar
│     │  └─ PhotosMainContentView
│     ├─ NativePhotosToolbar
│     ├─ ViewerToolbar
│     └─ RecycleBinToolbar
├─ Settings
│  └─ SettingsView
└─ ModelContainer
   └─ ImageGalleryMigrationPlan
```

`MainWindowMode` 是主窗口内容、标题和工具栏路由的单一派生模型。Viewer 优先于底层 Library/Recycle Bin 选择，因此打开照片后不会残留图库工具。

| 条件 | 模式 | 内容 | Toolbar |
|---|---|---|---|
| 已打开 Viewer | Viewer | `PhotoDetailView` | `ViewerToolbar` |
| 未打开 Viewer，侧边栏选中 Recycle Bin | Recycle Bin | 回收站图库 | `RecycleBinToolbar` |
| 其他 | Library | Grid/List/Timeline | `NativePhotosToolbar` |

## 3. 主窗口

### 3.1 Root 组合

`ImageGallery/Scenes/MainWindow/Root/` 是主窗口组合边界：

- `Actions/`：聚合 focused actions，让菜单、工具栏和键盘复用同一业务入口；含主窗口启动、恢复、清理和任务钩子。
- `Configuration/`：构造 modifier 所需的不可变配置，并定义 modifier 管线的稳定顺序。
- `DataSync/`：同步 SwiftData 查询、可见照片和 AppKit grid cache。
- `Input/`：接收 SwiftUI command/业务 action，并完成跨 Library/Viewer 模式的输入路由。
- `Presentation/`：窗口模式、sheet、dialog、alert 和 inspector 呈现。
- Root 根下的 `ContentView+*.swift` 只做组合分区扩展，不再为单文件职责另开子目录。

`ContentView` 只负责组合，不应重新吸收已分层的业务逻辑。

### 3.2 Photos-style shell

`ImageGallery/Scenes/MainWindow/Workspace/` 包含用户可见的主界面：

- `Sidebar/PhotosSidebar.swift`：图库、相簿和标签导航。
- `Shell/PhotosMainWindowView.swift`：主窗口 shell。
- `Shell/PhotosMainContent/`：Grid/List/Timeline 分流、空状态、浏览锚点与共享元素转场。主 View 只留属性、`body` 与叠放骨架；片段按职责收在 `Content/`（Grid、ListView、`PhotosViewerLayer`、`PhotosLibraryEmptyStateView`）、`Search/`（`PhotosSearchPanel`、`PhotosSearchFilterMenus`）与 `Session/`（`PhotoBrowsingAnchors`、`PhotosMemorySession`、`PhotosWorkspacePanel`、SharedTransition 与面板状态扩展）。主窗口的反馈与消息中心在 `Shell/PhotosMainWindowFeedback.swift`，工具栏项在 `Toolbar/PhotosMainWindowToolbar.swift` 与 `Toolbar/PhotosContextWorkspaceToolbar.swift`。
- `Grid/NativePhotosCollectionGrid.swift`：AppKit collection view 桥接，识别 NSCollectionView 原生选择、键盘焦点、拖拽和框选事件，再通过 bridge callback 交给 SwiftUI/业务 action。
- `Grid/Cell/NativePhotoCollectionItem.swift`：AppKit 网格单元。上下文菜单由 `NativePhotoCellContextMenu` 组装，角标与评分呈现由 `NativePhotoCellMetadataPresenter` 负责，悬停动画由 `NativePhotoCellHoverAnimator` 承担，音视频预览由 `NativePhotoCellMediaPreview` 承担；selector 动作留在 cell 上，协作对象通过 `item.contextMenuBuilder` / `metadataPresenter` / `hoverAnimator` / `mediaPreview` 访问。
- `Grid/PhotosThumbnailCell.swift`：缩略图视觉和 AX 状态。
- `Shell/ListTimeline/`：列表与时间线渲染器。

当前视图模式为 `grid`、`list`。Timeline 渲染器已移除；日期分组能力仍由 `PhotoStats.groupByDate` 提供（以 `capturedAt` 优先）。

### 3.3 缩略图尺寸

`ThumbnailSizingPolicy` 是持久化 nominal tier（用户期望尺寸）的唯一事实源：

| 档位 | pt |
|---|---:|
| extraSmall | 110 |
| small | 142 |
| medium（默认） | 175 |
| large | 207 |
| extraLarge | 240 |

用户缩放只在五档之间移动。`NativePhotoGridColumnPolicy` 用 nominal tier、可用宽度、间距和 inset 初次推导目标列数，再计算当前 effective cell width。侧边栏显示/隐藏和连续 resize 优先保留目标列数、调整 effective width；只在极窄窗口临时降低有效列数，不将其写回用户目标。

## 4. 工具栏与命令

`NativePhotosToolbar`、`ViewerToolbar` 和 `RecycleBinToolbar` 是三个独立 surface，由 `MainWindowMode.toolbarMode` 选择。

- Library：视图、缩放、筛选/排序、选择动作、删除和搜索。
- Viewer：返回、缩放、分享/收藏、旋转、信息和 More。
- Recycle Bin：恢复、永久删除和清空。

`MainWindowFocusedActions` 是命令执行边界。SwiftUI `Commands`、toolbar 和内容视图不应各自实现一套行为。文本输入优先遵循 responder chain，避免全局快捷键拦截编辑。

## 5. 状态与 ViewModel

`ContentViewModel` 是主窗口业务门面，按职责拆分 extension，并组合：

- `GridViewModel`：网格状态门面，保留可观察字段与轻量转发；导出会话、滚动锚点发布、搜索呈现、缩略图刷新令牌、语音播报与窗口级网格布局状态（`NativePhotoGridLayoutState`）由 `Grid/Collaboration/` 下的协作对象持有。元数据编辑（评分、色标、标签、备注、拍摄日期）、文件编辑（重命名、批量重命名、旋转）与删除流程（回收站、永久删除、重复清理）分别由 `GridMetadataEditor`、`GridAssetEditor`、`GridRemovalCoordinator` 承担，通过 `grid.metadataEditor` / `assetEditor` / `removalCoordinator` 访问。`Grid/Data/` 的 `GridPhotoDataCoordinator`、`GridSelectionDerivation`、`GridLibraryStatistics` 承担可见照片派生、选择派生与统计（`photoData` / `selectionDerivation` / `statistics`）；`Grid/Navigation/` 的 `GridNavigationCoordinator` 与 `GridSidebarEntityResolver` 承担查看器/键盘导航与侧栏实体解析（`navigator` / `sidebarEntities`）；`Grid/Organization/GridAlbumCoordinator` 承担移动与相簿成员操作（`albumCoordinator`）。协作对象不持有自身状态。布局状态通过 `NativePhotoGridViewportHost` 协议调用 AppKit 网格，不反向引用 Scenes。
- `ContentViewModel` 另有两个无状态协作对象：`sidebarEditor`（`ContentSidebarEditor`）承担相簿、智能相簿与标签 CRUD，`fileAvailability`（`ContentFileAvailabilityCoordinator`）承担外部文件监控、可用性刷新与原片重链接。
- `ImportViewModel`：导入进度与导入结果；浏览器页面、单图与批量导入由 `webImport`（`ImportWebCoordinator`）承担。
- `UserSettings`：用户偏好、外观、视图模式和缩略图档位。

状态修改必须通过已有 ViewModel/action 边界，并在必要时调用 `invalidatePhotoData()` 刷新可见数据版本。

## 6. 数据与文件安全

备份恢复分为请求与目录事务两步。可取消的校验阶段只生成内存数据。主线程在最后一次取消检查后原子写入 v2 请求并发起退出。旧版 v1 请求不再执行，需重新选择备份。启动时先处理上次未完成的目录替换，再消费请求、校验暂存库并替换目录。正式数据库打开后才提交目录事务。提交标记持久化后才应用偏好，再清理事务并构造 UserSettings。若提交后中断，恢复流程会重试剩余偏好处理。备份遍历遇到读取错误即失败，恢复在数据库验证前按原清单复核暂存副本。

网页和图片共用 WebImportConfirmationQueue。确认时分配会话 UUID，跨下载和重复项处理保留；仅当前会话的结束通知能释放队列。任务级 ID 继续拦截过期的异步回调。

### 6.1 SwiftData

- `ImageGallerySchema` / `ImageGalleryMigrationPlan` 管理版本模型。当前只发布一个版本：V8（`ImageGalleryCurrentSchema`），直接绑定实时顶层类；migration plan 无 stage，旧开发期 store 明确不兼容（loud fail，不自动删库）。
- 下一个持久化字段变更必须先把 V8 冻结为独立快照，再新增 V9 与唯一一个 V8 → V9 stage。历史 V1–V7 快照已于 2026-11-30 删除，见 `docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md`。
- schema 修改必须先更新 [`docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md`](docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md)对应的测试与迁移规则。
- 正常运行不会为规避错误主动删除用户 store 或 macOS saved state。

### 6.2 托管原片

- 默认根目录：应用容器内 `Application Support/ImageGallery/`。
- `PhotoStorage` 管理 `Photos/` 与 `PendingDeletion/`。
- 导入先记录目标再复制，失败时执行补偿。
- 重命名、永久删除等文件变更由 recovery journal 支持启动恢复。
- 回收站使用 `trashedAt` 表示软删除；永久删除使用 staging，不直接先删原片再存数据库。

### 6.3 网页图片导入边界

Safari 扩展只把 `imageURL` / `pageURL`（多选时另有 `batchId`）通过 `imagegallery://web-import` 交给宿主，**不自行下载**。宿主侧的安全边界固定为三段：

1. `AppDelegate.handleOpenURL` 严格解析参数（仅 `imageURL` / `pageURL` / `batchId`，拒绝未知键、重复键、超长值），只登记待确认请求，**不触发任何网络请求**。右键单图沿用无 `batchId` 的即时单图路径；工具栏按钮用 `activeTab` 注入 `picker.js`，同一次选择以 `batchId` 聚合成一批。
2. `PendingWebImportCoordinator` 按 `batchId` 短暂聚合后，`ImageGalleryApp` 展示来源主机与数量并要求用户显式确认，确认后才下发 `.importWebImages`；`ImportViewModel` 用单个任务下载整批，避免连续导入互相取消。批量下载沿用单图路径的取消/替换防护：`catch is CancellationError` 与 `URLError.cancelled` 都归为取消并生成报告，且任何清理共享 UI/临时状态前先用 `isCurrentImportOperation` 校验属主，避免被替换的旧任务抹掉新任务的状态。
3. `RemoteImageHostPolicy` 与 `WebImageDownloadService` 负责主机白名单、逐跳重定向校验、超时、大小与 `Content-Type` 校验；下载落在 App 私有 Caches 目录，再由 `ImageContentValidator` 校验字节后才进入托管存储。

`picker.js` 在主文档内枚举候选：`<img>` 的 `currentSrc` / `src`、懒加载属性声明的地址、CSS `background-image` 的 `url()`，并递归 open shadow root 与同源 iframe；跨域 iframe 因无 `contentDocument` 访问权而跳过。候选可标记"原图可选"（`srcset` 最大描述符或外层 `<a href>`），由用户显式勾选"优先最大图"后才替换地址。所有坐标换算到主视口，覆盖层只注入当前活动标签的主文档——Safari 的 `scripting.insertCSS` 不支持 `allFrames` / `frameIds`，因此不向子框架注入脚本或样式。

选择器对无法列出的图片给出明确诊断：内嵌地址（`data:` / `blob:`）、超长地址、非 HTTPS 协议、尚未加载、跨域框架分别计数，用户点"为什么有些图片没显示？"即可看到原因；由 canvas 绘制、封闭影子 DOM 或需要登录态的图片也会给出说明。批量发送返回 `sent` / `rejected` / `failed` 细分，覆盖层据此区分"来源不受支持"与"应用未运行"；受限页面注入失败时以工具栏标题短暂提示。

App target 与 Safari 扩展 target 共同编译 `Shared/RemoteImageHostPolicy.swift`；`background.js` 另有一份 JS 策略镜像，`scripts/tests/test_web_extension_contracts.py` 校验两份常量一致。两侧对 URL 长度的限制都以规范化后的 `href`（percent-encoded）为准，与 Swift 的 `absoluteString.utf8.count` 对齐——原始字符串按 UTF-16 计长会让含非 ASCII 路径的地址在扩展侧放行、原生侧拒绝。`scripts/tests/web_extension_runtime_test.mjs` 在 vm 沙箱中用 mock 的 `browser` API 真正执行 `background.js`，覆盖主机策略、非 ASCII 长度、去重、批量上限与 `sent/rejected/failed` 计数；`scripts/tests/picker_dom_test.mjs` 用一份手写的最小 DOM stub 执行整个 `picker.js`，覆盖枚举与去重、隐藏/过小/离屏/`aria-hidden` 过滤、懒加载与背景图来源、`srcset` 最大候选与 `data:` 跳过、20 张上限、发送载荷（`type` / `batchID` / `pageURL` / `images`）、失败提示、Esc 退出与滚动重定位、以及重复注入的开关语义。两份脚本都由契约套件自动调用。`test_web_extension_contracts.py` 另做一次**跨端键名比对**：把 `background.js` 实际发送的键与两个宿主（`SafariWebExtensionHandler` / `WebImportMessageHandler`）的白名单放在一起断言。此前脚本发送 `batchID`、宿主只认 `batchId`，整批被 `unknown-key` 拒绝，而 `sendNativeMessage` 既不抛错、计数又只按"调用返回"累加，界面照样报"已发送"——单侧测试都发现不了，只有同时读两端的测试能拦住。批量发送改走 `runtime.connectNative` 单端口：一次进程启动发送整批，`sendNativeMessage` 保留为无端口浏览器的回退与右键单图路径。端口没有内建超时，因此用 `nativeReplyDeadline` 兜住卡死的宿主；端口断开等同于抛错，剩余图片一次性计为未送达而不是逐张重试。宿主自己也有上限（`maximumMessagesPerProcess`），`maximumBatchSize` 必须落在其内，由契约测试跨端断言。

扩展只保留 URL 组装与消息校验，不申请 `host_permissions`、不使用 App Group、不在页面上下文中发起网络请求。覆盖 `data:` / `blob:` / 登录态图片的字节传输属于后续阶段：它需要为 App 与扩展开启同一 App Group（共享暂存目录 + 一次性 token），并要求在 Apple Developer 后台以真实 Team ID 注册 group；在具备该签名配置与可编译验证环境前不落地。完整威胁模型与残余风险见 `SECURITY.md`。

扩展注入到页面里的界面不能读取 App 的 String Catalog，因此 `picker.js` 与 `background.js` 各自带一张 `copy` 表（`en` / `zh-Hans` / `zh-Hant`），按 `api.i18n.getUILanguage()` 优先、`navigator.language` 兜底解析语言，未知语言回落到英文；`api` 在脚本入口一次性解析为 Safari 的 `browser` 或 Chromium 的 `chrome`（见 6.4）。占位符统一写成 `{0}` 形式以便各语言调整语序。契约要求表外不得残留任何面向用户的中文硬编码，且三张表的键集合与占位符集合必须一致，由 `scripts/tests/web_extension_i18n_test.mjs` 在沙箱中真执行校验。`manifest.json` 的名称与描述仍保持静态，避免在 `_locales` 资源未能随扩展打包时把 `__MSG_*__` 原样显示给用户；启用 `_locales` 前需先能构建并确认资源目录被完整打包。

### 6.4 Chromium 移植（Chrome / Edge / Brave）

Chromium 系浏览器不能承载 Safari 的原生消息处理器，需要一条独立的 stdio 宿主，因此移植只新增了「传输方式」，没有新增信任边界。

- **扩展**：`BrowserExtensions/Chrome/` 中只有 `manifest.json` 是独立文件（Chromium 用 `background.service_worker`，Safari 用 `background.scripts`）；`background.js` / `picker.js` / `picker.css` 与 `ImageGallerySafariExtension/Resources/` 下的同名文件**逐字节一致**，由 `scripts/sync-browser-extensions.sh` 从 Safari 源同步，`scripts/tests/test_browser_extension_contracts.py` 在漂移时失败。两个浏览器共用一份脚本，靠入口处 `typeof browser !== "undefined" ? browser : globalThis.chrome` 解析命名空间；消息类型、键与批量语义与 Safari 完全相同，因此 App 侧解析逻辑不需要分支。
- **原生宿主**：`NativeHost/ChromeNativeHost/` 实现 Chromium 的 stdio 协议（4 字节小端长度前缀 + UTF-8 JSON），逐帧校验 `imageURL` / `pageURL` / `batchId` 后组装 `imagegallery://web-import` 交给 LaunchServices。宿主**没有下载能力**（不含 `URLSession` / `URLRequest`）、不申请 `host_permissions`、不使用 App Group、不监听端口。主机策略直接编译 `Shared/RemoteImageHostPolicy.swift`，键白名单与 `SafariWebExtensionHandler` 及 `AppDelegate.webImageImportRequest` 三方一致，由契约测试断言。
- **注册**：`scripts/install-chrome-native-host.py` 从 `background.js` 读取主机名（避免两处常量漂移），优先读 `manifest.json` 里钉住的公钥 `key`，按 Chromium 规则派生扩展 ID（公钥 DER 的 SHA-256 前 32 个 hex 位、0–f 映射 a–p）；没有 `key` 时才回退到未打包扩展的路径规则。结果写入各浏览器 `~/Library/Application Support/<vendor>/NativeMessagingHosts/<name>.json` 的 `allowed_origins`；`--extension-id` 可覆盖，`--dry-run` / `--uninstall` 便于回退。
- **验证**：宿主是独立可执行文件，`scripts/build-native-host.sh` 用 `swiftc` 直接编译，不依赖 Xcode 工程、DerivedData 或签名身份，因此本机构建受限时仍可编译运行。`scripts/tests/native_host_runtime_test.py` 编译协议源码并用真实帧驱动：接受/拒绝矩阵（协议、凭据、端口、IP 字面量、保留后缀、超长、非 ASCII 编码膨胀、非法 `batchId`、未知键、畸形 JSON）、单流多帧顺序，以及产品二进制在 EOF、拒绝帧、超长前缀、截断帧下的行为。测试用 stub 替代最后的 `NSWorkspace.open`，避免唤起 App；该调用是唯一未被执行的分支。
- **分发前置**：本地调试从 `build/NativeHost/` 运行；正式构建应签名宿主并放入 `ImageGallery.app/Contents/Helpers/`，由 App 首次启动时注册清单；上架商店后需沿用同一对密钥，或改用商店分配的固定 ID 重写 `allowed_origins`。

详细安装步骤与已知限制见 `BrowserExtensions/README.md`。

### 6.5 一键安装（设置 → 浏览器）

设置里有一个「浏览器」分类，每个浏览器一行、一个「安装插件」按钮；点开是一个安装面板（`BrowserExtensionInstallSheet`），面板把这次安装拆成步骤逐条给出结果。能自动跑完的步骤在面板打开时就跑完，剩下的步骤明确写出"需要你做什么"，并给出直达按钮。

可以自动化的范围由 Apple 与 Chromium 的安全模型决定，代码按这个边界分层，不做超出边界的承诺：

| 步骤 | Safari | Chromium | 必须由人做？ |
|---|---|---|---|
| 扩展文件就位 | 内嵌 `Contents/PlugIns/…appex` | 内嵌 `Contents/Resources/Chrome` | 否 |
| 原生宿主登记 | 不需要 | 写 `NativeMessagingHosts/<host>.json` | 是，一次目录授权 |
| 加载扩展 | 已随 App 安装 | 浏览器扩展页「加载已解压」 | 是，一次点击 |
| 启用 | Safari 设置里的开关 | 加载即启用 | 是，一次点击 |

实现要点：

- **状态读取**：`SFSafariExtensionManager.getStateOfSafariExtension` 是唯一可信来源，查询失败与未完成都归 `unknown`，绝不回落到"看起来已启用"。面板在打开时、以及 App 重新激活时重读——最常见的路径就是"去 Safari 打开开关再回来"。
- **宿主打包**：`ImageGalleryNativeHost` 是独立 target（`com.apple.product-type.tool`），由 Xcode 编译并签名，再经 Copy Files 阶段落到 `Contents/Helpers/`。**不用 Run Script 编译**：`ENABLE_USER_SCRIPT_SANDBOXING` 会拦住 `swiftc` 的宏插件缓存目录（`~/.swiftpm/security`），脚本阶段必然失败。宿主是发布产物的一部分，就该由构建系统负责编译与签名。
- **清单写入**：Chromium 只从 `~/Library/Application Support/<vendor>/NativeMessagingHosts/` 读宿主清单，而 App 是沙盒进程，写不进去。唯一合法路径是让用户在 `NSOpenPanel` 里授权一次该目录，随后写入清单并保存 security-scoped bookmark 供后续复用。授权失效（浏览器重装、目录搬迁）会退回 `needsPermission` 并给出"重新授权"。
- **目录选择器的几何**：`NSOpenPanel` 不能选中"它当前正在显示的目录"——没有选中项时确认按钮保持禁用，能点到的只有该目录的子项。因此面板预设到目标目录的**上一级**（`ChromiumHostInstaller.grantPanelDirectory`），并打开 `showsHiddenFiles`（`~/Library` 默认隐藏，浏览器从未启动时面板会回落到这里）与 `canCreateDirectories`（Chrome 首次启动前 `…/Google/Chrome` 并不存在）。选错时重新弹面板并在说明里给出完整期望路径，而不是让流程停在错误上。
- **交接路径**：Chromium 的「加载已解压」同样是目录选择器，粘贴目标目录本身会让面板进入该目录、留下"无可选、按钮禁用"——这正是"选不了目标文件夹"的另一种表现。因此复制的始终是扩展目录的上一级（`BrowserExtensionIntegration.handoffDirectory`），步骤文案再点出要选中的文件夹名。
- **扩展 ID**：`manifest.json` 钉住一对 RSA 公钥（`key`），ID 由公钥 DER 的 SHA-256 派生（前 32 个 hex 位、0–f 映射 a–p），与扩展放在哪个目录无关。此前按未打包扩展的路径规则推导：App 每次重建到新的 DerivedData、或用户拖动过 `.app`，ID 就会变，已写入各浏览器的 `allowed_origins` 随之失效——浏览器只回 `hostForbidden`，而界面仍显示"已安装"。没有 `key` 的扩展（旧构建）仍走路径回退，因此两条规则都保留并各有测试。私钥不入库，unpacked 加载不需要；若要发布 `.crx` 或商店版本并沿用同一 ID，须自行保存与 `key` 对应的私钥。`scripts/install-chrome-native-host.py` 是仓库内的等价实现，golden ID 由两侧契约测试共同固定。
- **失败回退**：每一步独立持有结果。用户在授权面板点取消 → `CancellationError`，步骤回到"需要你操作"而不是"失败"；路径不符（按**完整路径**比对，不再只看目录名）→ 拒绝写入并给出完整期望路径，避免生成一份浏览器读不到却显示"已安装"的清单；写入失败 → 报出清单路径而不是底层 Cocoa 错误；某一步失败不影响其它步骤的结论，面板底部汇总剩余项。
- **步骤收敛**：构建内已就位的"扩展文件"步骤在通过后不显示——它是构建期事实，一行永远绿的说明只会把真正需要人的步骤往下推；Safari 不再单独列出"复查"，因为 `enable` 步骤读的就是 `SFSafariExtensionManager` 的实时状态，两行同源即冗余。宿主登记成功后追加一次"重启浏览器"的提示，避免扩展已加载时首次导入报"找不到宿主"而看起来像装坏了。
- **清单漂移**：清单里的 `path` 是绝对路径，Chromium 原样保存且从不修正。App 被移动或替换后，清单仍然存在、但宿主已无法启动——只看"文件在不在"会得出错误结论。`state(for:)` 因此会读回清单并比对两项：当前 `hostExecutableURL.path`，以及 `allowed_origins` 里的 ID 是否等于按当前扩展算出的 ID。任一不符归 `outdated` 并提示重新登记（重登记即重写，Bookmark 仍可复用，不需要再授权）。只比 `path` 会漏掉扩展身份这一半——清单存在且路径正确，浏览器仍会拒绝每一次发送。两种原因分开建模（`OutdatedReason`）是因为补救动作不同：`hostPathMoved` 只需重登记，`extensionIdentityChanged` 还必须先在扩展页面点一次「重新加载」，否则浏览器仍以旧 ID 发起请求，新写的清单照样被拒。

`BrowserExtensionIntegration`、`ChromiumHostInstaller`、`BrowserExtensionInstallFlow` 三层职责清晰：状态与浏览器探测 → 清单读写与授权 → 步骤编排。前两层的判定逻辑都是可注入的纯函数，`ImageGalleryTests/BrowserExtension/BrowserExtensionIntegrationTests.swift` 与 `ChromiumHostInstallerTests.swift` 因此不需要机器上真的装有 Safari 或 Chrome；`chromiumExtensionFolder` 与 `hostExecutableURL` 的断言同时充当产物回归守卫。

面板底部的结论只由一个 `Outcome` 表示（检查中 / 待你操作 / 已完成 / 有失败），图标与句子同源，不会出现"打勾 + 仍在检查"。计数文案用 `%ld`：`String(format:)` 接受任何 `CVarArg`，把 `Int` 交给 `%@` 会让 CFStringAppendFormat 把整数当对象指针解引用，表现为打开面板即 SIGSEGV。`scripts/tests/test_localized_format_contracts.py` 扫描全部 `String(format: Copy.*, …)` 调用点，按目录逐语言比对占位符数量与实参数量，并禁止 `%@` 接收无法判定为字符串的表达式。

## 7. Viewer

`PhotoDetailView` 组合 Viewer，`PhotoDetailViewModel` 管理当前照片、缩放、inspector 和导航状态。

- 浏览预览最大边为 2048 px；1:1 指当前解码预览的实际尺寸。
- 双击围绕指针点缩放。
- 图片放大后可平移；页面水平滑动与内部缩放/平移手势同时识别，在可导航时切换上一张/下一张。
- inspector 占用内容布局区域，不覆盖工具栏。
- 返回 Library 时定位当前照片。

截至 2026-12-12，新增的 `MediaPlaybackCanvas.swift` 共 613 行，超过第 1 部分列出的 400 行上限。播放会话、原生滑块与图层适配仍在同一文件，后续可按职责拆分。

当前媒体入口按类型分流：图片、文档、视频和音频进入 Viewer，网页链接交给默认浏览器。音视频使用 AVFoundation 的 `AVPlayer`，视频通过 `AVPlayerLayer` 呈现；播放控件由查看器提供，媒体切换或退出时释放播放项。实现范围与待验收项见[查看器内音视频播放方案](docs/design/VIEWER-MEDIA-PLAYBACK-PLAN-2026-12-11.md)。

文档共享转场目前以缩略图画面飞行，再交接实时文档视图；Markdown 在打开和返回时仍存在用户可见的内容替换，用户决定暂缓。图片详情面板性能改动及照片共享转场是后续 Viewer 改动需要保护的回归范围。

## 8. 设置、外观与本地化

Settings 是独立 utility scene，不共用主窗口 frame/restoration 身份。

- 外观：跟随系统/浅色/深色，即时应用并持久化。
- 语言：英文、简体中文、繁体中文。启动语言以 launch-language 合同统一，保存后下次启动生效。
- Reduce Motion 和 Increase Contrast 由 `AccessibilityDisplayPreferencePolicy` 统一消费。
- 生产文案通过 `Copy` / `Term` 和 `Localizable.xcstrings` 提供，不在 View 内新增裸字符串。

## 9. 性能

大图库结论以 Release + 10k/50k fixture 为准，见：

- [`docs/audit/PHASE7-PERFORMANCE-BASELINE-2026-07-17.md`](docs/audit/PHASE7-PERFORMANCE-BASELINE-2026-07-17.md)
- [`docs/audit/PHASE7-PERFORMANCE-BUDGET.json`](docs/audit/PHASE7-PERFORMANCE-BUDGET.json)

当前策略：

- 仅快照照片身份，元数据修改显式 invalidate。
- AppKit grid 仅在照片集合 revision 变化时重建 ID/map。
- 文件存在性 fetch/scan 在后台 ModelContext 运行。
- 缩略图按可见区域异步解码和缓存，不随图库总量同步解码。

## 10. 测试与发布边界

- `ImageGalleryTests`：Swift Testing 单元/集成套件。
- `ImageGalleryUITests`：真实 App 启动、隔离 store/storage/defaults 的端到端流程。
- `scripts/run-static-analysis.py`：private-accessor、log-privacy、document-status、Localization Catalog、中文界面硬编码和[跨层增量检查](docs/standards/architecture-rules.md)均为 gate；默认同时扫描 `ImageGallery/`、`ImageGallerySafariExtension/`、`Shared/` 与 `NativeHost/`，新增源码目录需通过 `--extra-source-root` 纳入。访问控制判定以编译器与 private-accessor gate 为准。
- `scripts/release-gate.rb`：sandbox、hardened runtime、entitlements、privacy manifest、CI 与 project 结构。
- Release archive、签名、公证和安装验证不得由 Debug 测试代替。

## 11. 修改规则

1. 新业务行为先寻找已有 action/ViewModel/service 边界，不在 View 内建第二份逻辑。
2. 主窗口内容、标题和 toolbar 只通过 `MainWindowMode` 路由。
3. 网格交互保持在 `NativePhotosCollectionGrid` 的窄 AppKit 边界内。
4. 文件操作保留 journal/staging 边界，不为 UI 简化牺牲恢复能力。
5. 性能修改先采样后实施，不以 LOC 或主观流畅度代替证据。
