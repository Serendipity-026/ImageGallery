# DS-05.1 · 符号清册与图标审查

2026-12-20 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md) · [按动作查图标](actions.md)

基准 484cbf19，macOS 27.3，简体中文。本轮建立清册，记录问题和复验条件，保留应用现有外观及动作。优先核对图库缩放按钮的辅助功能名称，再处理不靠颜色区分的开合状态。建议保留现有暖灰、暖棕和深墨色体系。

## 一、先看实窗

| 场景 | 浅色 | 深色 | 对照结果 |
|---|---|---|---|
| 图库单选 | [浅色图库](symbols-library-light.png) | [深色图库](symbols-library-dark.png) | 搜索、消息、筛选、导入、导出、移到最近删除、显示信息及缩放均在同一中心线上。单选时批量信息禁用 |
| 查看图片 | [浅色查看器](symbols-viewer-light.png) | [深色查看器](symbols-viewer-dark.png) | 返回、缩放、分享、详情、更多保持同一中心线。初始最小倍率下缩小禁用 |

隔离图库含 3 张测试图。窗口截图 2940 × 1846 像素，固定浅色或深色，未强制其他辅助显示选项。截图取自 C 轮。[辅助功能快照表](accessibility.tsv)保留 B、C 两轮共 64 行，逐项列出 label、title、是否可用和边界。每轮两种外观各读 9 个图库和 6 个查看器入口，C 轮还在放大后各复读 2 个图库按钮。

- 15 个入口的辅助功能边界中心均距窗口顶部 26 pt。13 个为 32 × 32 pt，搜索为 36 × 52 pt，更多菜单为 22 × 16 pt。后者 label 为空，title 为“更多”，能通过菜单角色定位并命中。仅凭内层边界不能断言鼠标热区过小，后续按 [DS-03.3](../DS-03.3/README.md) 的边缘点击方法验证。
- **图库放大名称有误读风险。** 两轮浅色快照里，libraryToolbarZoomIn 和 libraryToolbarZoomOut 都返回“缩小缩略图”。C 轮点击加号后数值确实增大，名称仍重复，减号能恢复初始值。两轮深色完整树读数正常。初次逐控件查询也曾在深色出现重复，不能归因于主题。[按钮源码](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Toolbar/NativePhotosToolbar.swift)与[文案定义](../../../../../ImageGallery/Domain/Localization/Copy/Copy+Accessibility.swift)区分了两者。根因尚未定位，需复测冷启动、切换外观及 VoiceOver 实听。
- [实窗测试](../../../../../ImageGalleryUITests/Regression/SymbolInventoryUITest.swift)末轮两项通过。断言覆盖标识唯一、纵向中心、普通按钮名称非空与最小范围、菜单可命中及缩放往返。名称正确性按快照人工核对，测试通过不表示上述重复名称已解决。

## 二、优先处理的问题

| 优先级与去向 | 源码与差异 | 处理建议及验收条件 |
|---|---|---|
| P1 · DS-05.2 首项 | 图库加减号的名称可能相同，见上方实测 | 同一窗口连续采集两个控件，确认读出“放大缩略图”和“缩小缩略图”，两端禁用后也不能串名。修正后增加精确名称断言 |
| P1 · DS-05.2 | [搜索与消息](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Toolbar.swift)和[详情](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Toolbar/ViewerToolbar.swift)的开合主要依靠前景色。[标注工具](../../../../../ImageGallery/Features/Markup/MarkupSheet+Sheet.swift)也用色彩标当前工具 | 区分持久选中与悬停。以同尺寸底形或稳定轮廓补充状态，灰阶仍可识别，保留选中特征及展开值。消息数字只表示未读，筛选填充只表示条件有效 |
| P1 · DS-05.2 | [播放器](../../../../../ImageGallery/Features/PhotoViewer/Playback/MediaPlaybackControls.swift)的音量为零和已静音均显示 speaker.slash，操作名称只随静音布尔值改变 | 分开测试有声、零音量、静音、静音且为零。按键前能预判下一动作，取消静音时不擅自改音量 |
| P2 · DS-05.2 | [图库排序](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Toolbar/NativePhotosToolbarSortMenu.swift)与项目排序用同一双箭头，分别缩放到 90% 和 100%。[工具栏规格](../../../../../ImageGallery/UI/Components/Navigation/ToolbarIconStyle.swift)为 14 pt，LayoutMetrics.toolbarIcon 仍保留 15 pt，未见其调用 | 同位置对照两种倍率。统一相同层级的绘制参数，保留菜单与工具栏的容器差异。先确认引用再处理历史常量 |
| P2 · DS-05.3 | [查看器更多](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Toolbar/ViewerToolbar.swift)与[右键菜单](../../../../../ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift)的适应窗口同名异形 | 两处都用 zoomPopoverFit。优先试用带放大镜的适应图案，与进入沉浸、实际大小并列验证。核对实际缩放结果 |
| P2 · DS-05.3 | [音频空态](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/LibraryEmptyStatePresentation.swift)用 music.note，侧栏、搜索、列表及播放画布用 waveform | 同一媒体类型优先复用波形。对照无内容、无匹配和加载失败，确认解释及下一动作。检查[项目封面](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/AlbumOverview/AlbumCoverImage.swift)网页回退和重复项文档回退 |
| P2 · DS-05.3 | 加入项目有 folder、rectangle.stack、rectangle.stack.badge.plus。复制路径与重复项共用 doc.on.doc，导出与分享共用 square.and.arrow.up | 区分容器、加入动作和成员勾选。并排出现的不同命令应有稳定可见差异。先核对菜单标题、帮助和快捷键，再决定是否更换符号 |
| P2 · DS-05.3 | [搜索条件](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainContent/Search/PhotosMainContentView+Search.swift)与[筛选条件](../../../../../ImageGallery/Features/Filter/FilterPanelView.swift)的移除图案一实一空。关闭面板与删除单条消息都用 xmark | 先确认清除范围，用具体对象命名。复测点按、Escape、焦点返回、保留其他条件和只清除一条消息 |

**保留的差异**包括返回上级与前后翻页、素材评分与最低评分条件、收藏图案与实际选中、常规删除与永久删除，以及正文提示与大幅失败占位。不同用途不按字面频率强行合并。缩放菜单的放大镜与工具栏加减号是场景差异，未接线的旧缩放组件不能算成第二套在用工具栏。

## 三、清册口径

| 文件 | 记录单位与读法 |
|---|---|
| [动作表](actions.md) | 141 个候选名均能按动作或资源用途查到。记录字阶、字重、视觉占位、名称来源及保留理由 |
| [调用表](sites.tsv) | 506 个 Swift 文件中有 66 个文件包含 309 处目标实参。每行保留源码路径与行号、局部声明、传入表达式、标题、样式链、辅助功能与帮助线索 |
| [来源表](sources.tsv) | 430 条表达式或声明与符号的映射。含 50 个 IconNames 常量、智能文件夹可选值、条件分支及备用定义。复用同一行号的多个候选不代表屏幕上有多个按钮 |
| [符号表](symbols.tsv) | 去重后 141 个本机 AppKit 可解析名称。逐个以 14 pt regular 加载，记录 NSImage.size 和来源行数。包含 5 个仅从备用排序属性补录的名字 |

309 处实参中，应用源码 292 处，预览 9 处，组件展示 3 处，胶片带关闭路径 3 处，未见接线的旧缩放组件 2 处。应用源码包括 systemImage 159、systemName 62、systemSymbolName 4、icon 42、symbol 25。此口径包含转传层，不能当作可见控件数量。169 处直接字符串中 98 处对应已有的 29 个常量，另有 70 处直接引用常量、16 处可提取分支候选、37 处需追溯上游。优先治理同义异形，单纯重复字面量排在其后。

37 处转传或动态表达式按五条路径回查。项目和智能文件夹取持久化名称；评分、批量成员和反馈取状态；媒体类型取列表、封面、搜索或空态映射；设置、侧栏、菜单、快捷键和翻页取配置值；通用占位及按钮取调用者参数。运行时自定义字符串无法静态穷举。表中破折号仅表示本层未取得信息。修饰链可能包含外层容器，辅助功能列也可能来自组合元素。

**视觉尺寸的限制**。14 pt 下有 86 个图像的宽或高超过 16 pt。双箭头 20 × 16，分享 16 × 19，更多 15 × 5，返回 11 × 14。此为统一字号下的图像布局尺寸，含内置留白。不能直接推导实际可见笔画、裁切或命中边界。后续对比须分别看原始尺寸、光学缩放、画布、点击范围及辅助功能边界。

## 四、复跑

在 Git 根目录使用本机 Xcode 工具链。扫描器读取 SwiftSyntax 语法树，不执行应用代码。只统计主应用源目录，未扫描扩展图标、应用图标文件或自绘图形。保留原有字面量频率脚本供历史对照。

```bash
bash scripts/scans/symbol-inventory.sh /tmp/ImageGallery-symbol-review
bash scripts/scans/symbol-inventory.sh --check
```

[脚本入口](../../../../../scripts/scans/symbol-inventory.sh)使用[语法扫描器](../../../../../scripts/scans/symbol-inventory.swift)。检查模式复核两张源码表及符号名、常量与来源计数。不同系统的图像尺寸允许变化。新增命名方式、功能开关变更或移动文件后应复核分类。行号变化也会触发差异，历史快照用于比较，不作为日常构建门禁。UI 测试使用 ImageGallery scheme，单独运行 SymbolInventoryUITest 与 DarkSymbolInventoryUITest，日志筛选 DS05|。实窗样本只涵盖图库与图片查看器的 15 个入口，其他界面按源码审查，未做全量 VoiceOver 或其他系统版本验证。
