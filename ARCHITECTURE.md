# ImageGallery 当前架构

> 更新日期：2026-07-19
> 适用版本：当前工作树
> 任务与发布状态以 [`docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md) 为准。

本文只描述当前生产路径。版本演进、已关闭审计项和历史方案保留在 `docs/audit/`、`docs/design/` 和 `CHANGELOG.md`，不在本文重复。

## 1. 设计边界

ImageGallery 是单主窗口的 macOS 照片管理应用：

- SwiftUI 负责 Scene、状态组合、业务操作和大部分界面。
- AppKit 只用于需要桌面级交互或系统接口的窄边界，例如原生照片网格、搜索 first responder、窗口身份和分享/Finder 操作。
- SwiftData 保存 `Photo`、`Folder`、`Tag` 和 `SmartFolder`。
- 原片由 `PhotoStorage` 复制到应用托管目录；文件操作通过恢复日志与 staging 保护数据一致性。
- 应用不上传照片或遥测数据。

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
│     ├─ LibraryToolbar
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
| 其他 | Library | Grid/List/Timeline | `LibraryToolbar` |

## 3. 主窗口

### 3.1 Root 组合

`ImageGallery/Scenes/MainWindow/Root/` 是主窗口组合边界：

- `Actions/`：聚合 focused actions，让菜单、工具栏和键盘复用同一业务入口。
- `Configuration/`：构造 modifier 所需的不可变配置。
- `DataSync/`：同步 SwiftData 查询、可见照片和 AppKit grid cache。
- `Input/`：接收 SwiftUI command/业务 action，并完成跨 Library/Viewer 模式的输入路由。
- `Lifecycle/`：主窗口启动、恢复、清理和任务钩子。
- `Presentation/`：窗口模式、sheet、dialog、alert 和 inspector 呈现。
- `Pipeline/`：以稳定顺序应用上述 modifier。

`ContentView` 只负责组合，不应重新吸收已分层的业务逻辑。

### 3.2 Photos-style shell

`ImageGallery/Scenes/MainWindow/PhotosStyle/` 包含用户可见的主界面：

- `Sidebar/PhotosSidebar.swift`：图库、相簿和标签导航。
- `Shell/PhotosMainWindowView.swift`：主窗口 shell。
- `Shell/PhotosMainContentView.swift`：Grid/List/Timeline 分流。
- `Grid/NativePhotosCollectionGrid.swift`：AppKit collection view 桥接，识别 NSCollectionView 原生选择、键盘焦点、拖拽和框选事件，再通过 bridge callback 交给 SwiftUI/业务 action。
- `Grid/PhotosThumbnailCell.swift`：缩略图视觉和 AX 状态。
- `Shell/ListTimeline/`：列表与时间线渲染器。

当前视图模式为 `grid`、`list`。Timeline 渲染器已移除；日期分组能力仍由 `PhotoStats.groupByDate` 提供（以 `capturedAt` 优先）。

### 3.3 缩略图尺寸

`ThumbnailSizingPolicy` 是持久化 nominal tier（用户期望尺寸）的唯一事实源：

| 档位 | pt |
|---|---:|
| minimum | 50 |
| compact | 70 |
| small | 110 |
| medium（默认） | 200 |
| large | 240 |

用户缩放只在五档之间移动。`NativePhotoGridColumnPolicy` 用 nominal tier、可用宽度、间距和 inset 初次推导目标列数，再计算当前 effective cell width。侧边栏显示/隐藏和连续 resize 优先保留目标列数、调整 effective width；只在极窄窗口临时降低有效列数，不将其写回用户目标。

## 4. 工具栏与命令

`LibraryToolbar`、`ViewerToolbar` 和 `RecycleBinToolbar` 是三个独立 surface，由 `MainWindowMode.toolbarMode` 选择。

- Library：视图、缩放、筛选/排序、选择动作、删除和搜索。
- Viewer：返回、缩放、分享/收藏、旋转、信息和 More。
- Recycle Bin：恢复、永久删除和清空。

`MainWindowFocusedActions` 是命令执行边界。SwiftUI `Commands`、toolbar 和内容视图不应各自实现一套行为。文本输入优先遵循 responder chain，避免全局快捷键拦截编辑。

## 5. 状态与 ViewModel

`ContentViewModel` 是主窗口业务门面，按职责拆分 extension，并组合：

- `GridViewModel`：可见照片、选择、排序、筛选、网格操作。
- `ImportViewModel`：导入进度与导入结果。
- `UserSettings`：用户偏好、外观、视图模式和缩略图档位。

状态修改必须通过已有 ViewModel/action 边界，并在必要时调用 `invalidatePhotoData()` 刷新可见数据版本。

## 6. 数据与文件安全

### 6.1 SwiftData

- `ImageGallerySchema` / `ImageGalleryMigrationPlan` 管理版本模型。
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

App target 与 Safari 扩展 target 共同编译 `Shared/RemoteImageHostPolicy.swift`；`background.js` 另有一份 JS 策略镜像，`scripts/tests/test_web_extension_contracts.py` 校验两份常量一致。两侧对 URL 长度的限制都以规范化后的 `href`（percent-encoded）为准，与 Swift 的 `absoluteString.utf8.count` 对齐——原始字符串按 UTF-16 计长会让含非 ASCII 路径的地址在扩展侧放行、原生侧拒绝。`scripts/tests/web_extension_runtime_test.mjs` 在 vm 沙箱中用 mock 的 `browser` API 真正执行 `background.js`，覆盖主机策略、非 ASCII 长度、去重、批量上限与 `sent/rejected/failed` 计数；`scripts/tests/picker_dom_test.mjs` 用一份手写的最小 DOM stub 执行整个 `picker.js`，覆盖枚举与去重、隐藏/过小/离屏/`aria-hidden` 过滤、懒加载与背景图来源、`srcset` 最大候选与 `data:` 跳过、20 张上限、发送载荷（`type` / `batchID` / `pageURL` / `images`）、失败提示、Esc 退出与滚动重定位、以及重复注入的开关语义。两份脚本都由契约套件自动调用。

扩展只保留 URL 组装与消息校验，不申请 `host_permissions`、不使用 App Group、不在页面上下文中发起网络请求。覆盖 `data:` / `blob:` / 登录态图片的字节传输属于后续阶段：它需要为 App 与扩展开启同一 App Group（共享暂存目录 + 一次性 token），并要求在 Apple Developer 后台以真实 Team ID 注册 group；在具备该签名配置与可编译验证环境前不落地。完整威胁模型与残余风险见 `SECURITY.md`。

扩展注入到页面里的界面不能读取 App 的 String Catalog，因此 `picker.js` 与 `background.js` 各自带一张 `copy` 表（`en` / `zh-Hans` / `zh-Hant`），按 `browser.i18n.getUILanguage()` 优先、`navigator.language` 兜底解析语言，未知语言回落到英文；占位符统一写成 `{0}` 形式以便各语言调整语序。契约要求表外不得残留任何面向用户的中文硬编码，且三张表的键集合与占位符集合必须一致，由 `scripts/tests/web_extension_i18n_test.mjs` 在沙箱中真执行校验。`manifest.json` 的名称与描述仍保持静态，避免在 `_locales` 资源未能随扩展打包时把 `__MSG_*__` 原样显示给用户；启用 `_locales` 前需先能构建并确认资源目录被完整打包。

## 7. Viewer

`PhotoDetailView` 组合 Viewer，`PhotoDetailViewModel` 管理当前照片、缩放、inspector 和导航状态。

- 浏览预览最大边为 2048 px；1:1 指当前解码预览的实际尺寸。
- 双击围绕指针点缩放。
- 图片放大后可平移；页面水平滑动与内部缩放/平移手势同时识别，在可导航时切换上一张/下一张。
- inspector 占用内容布局区域，不覆盖工具栏。
- 返回 Library 时定位当前照片。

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
- `scripts/run-static-analysis.py`：private-accessor、log-privacy、document-status、Localization Catalog 为 gate，i18n 为 advisory；默认同时扫描 `ImageGallery/` 与 `ImageGallerySafariExtension/`，新增源码目录需通过 `--extra-source-root` 纳入。访问控制判定以编译器与 private-accessor gate 为准。
- `scripts/release-gate.rb`：sandbox、hardened runtime、entitlements、privacy manifest、CI 与 project 结构。
- Release archive、签名、公证和安装验证不得由 Debug 测试代替。

## 11. 修改规则

1. 新业务行为先寻找已有 action/ViewModel/service 边界，不在 View 内建第二份逻辑。
2. 主窗口内容、标题和 toolbar 只通过 `MainWindowMode` 路由。
3. 网格交互保持在 `NativePhotosCollectionGrid` 的窄 AppKit 边界内。
4. 文件操作保留 journal/staging 边界，不为 UI 简化牺牲恢复能力。
5. 性能修改先采样后实施，不以 LOC 或主观流畅度代替证据。
