# DS-07 · 交互与微动效复测

2026-12-24，macOS，简体中文，隔离图库。以下记录区分旧版实测与修改后的待验项。

## 即时反馈与往返

- 工具退出悬停时清理反馈，缩略图说明文字在目标透明度相同时沿用现有动画。首轮网格交互、减少动态效果、共享转场、搜索清除和侧栏伸缩定向用例通过。

### DS-07.1 悬停与取消

[修改前](feedback-before.mp4)和[修改后](feedback-after.mp4)均为深色隔离窗口无声实录。ToolbarFeedbackUITest 在缩略图与筛选按钮间往返 3 次，按住 0.15 秒拖到缩略图后松开，再点击并用 Esc 关闭。

原有悬停结束事件可能延迟至松手。现在[共享工具栏](../../../../../ImageGallery/UI/Components/Navigation/ToolbarIconStyle.swift)同时跟踪拖动位置，移出控件边界即移除底色及图标偏移。打开面板后移出仍保留短线。按钮继续处理点击与取消。

以每秒 30 次采样按钮左侧内缘的 6 × 8 像素区域，观察从按下到下一次点击之间的亮度。修改前，按住拖动一段的连续亮底约 2.8 秒，修改后约 0.8 秒，拖离后保持正常底色。两段视频的窗口宽度和操作时刻略有不同，时长只用于对照。三次往返均有独立反馈，未见额外闪烁。自动化另断言拖离不打开、点击打开、Esc 关闭、选中态与热区位置一致。

### 查看器往返预检

- [宽窄窗口用例](../../../../../ImageGalleryUITests/Regression/DesignContinuityUITest.swift)使用 3 张素材。窄窗首轮返回后读到约 219.5 pt，进入前约 112 pt。两次读取来源不同，无法据此确定布局变化幅度。现统一使用窗口快照，核对同一素材的位置、宽度（误差 1 pt）和选中态。
- [图库布局](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/NativePhotoGridLayout.swift)在查看器覆盖期间保留列数，返回后等侧栏稳定再判断是否重排。恢复自动化后，宽窄往返、窄窗详情恢复、密度和本地化共 5 项通过。查看期间手动缩放窗口仍需单独复核。
- 复测时运行 WideContinuityUITest、NarrowContinuityUITest 和 NarrowLibraryWindowTest，保留悬停、详情及返回截图。另检查 Return、Esc 与中断转场。

| 窗口宽度 | 进入前 | 返回后 | 两次测量结果（pt） |
|---|---|---|---|
| 690 | [图库](design-density-narrow-grid.png) | [返回](design-returned-narrow.png) | x 600，y 311，宽 219.499，保持选中 |
| 1470 | [图库](design-density-wide-grid.png) | [返回](design-returned-wide.png) | x 210，y 99，宽 203.332，保持选中 |

标准验收 accept-20261224-110856 通过 1345 项，失败 0 项，跳过 1 项 Time Machine 属性测试。包含隐藏图库列数用例。工具栏拖离调整后复跑 8 项实窗回归，筛选面板 3 项、宽窄窗口各 1 项、减少动态效果、工具栏图标和拖离取消均通过。

## 后续项目的预检

- Debug 密度对照首轮三种间距为 4、8、12 pt，高度为 227、255、283 pt。浅色样本等宽 282 pt，深色窄窗为 198.5、199、198.5 pt。新增阴影后[浅色](density-light.png)和[深色窄窗](density-dark-compact.png)复测尺寸不变。仅展示页试验，不调整正式应用默认密度。
- 本次 3 张素材在 690 和 1470 pt 窗口中分别有 2、3 张完整落在窗口内。详情属性按名称匹配分别为 1 和 3 项，窄窗截图中部分属性实际可见。辅助功能匹配数不能直接用作可见属性数。
- 简中删除流程统一称为「最近删除」，恢复和清空用例已通过。空图库引导文字的本地化断言已同步并通过。

## DS-07.2 搜索与面板

2026-12-24，macOS，简体中文。[连续开合用例](../../../../../ImageGalleryUITests/Regression/PanelContinuityUITest.swift)使用隔离图库。图库测量取完全可见的第一行，按从左到右的素材标识比较，纵坐标相对于图库滚动视口顶边。筛选与详情面板内部另用短窗口测量。

### 图库与焦点

- 从图库进入搜索时，先用 Esc 清空搜索词，再按 Esc 或点击工具栏搜索按钮关闭。关闭后方向键接续原选择。筛选已打开时，⌘F 进入搜索，第一次 Esc 退出空搜索并保留筛选，第二次关闭筛选。连续执行两轮后再测方向键。
- [行位置计算](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/NativeGridPanelAnchor.swift)按行高与行间距之和换算相对位置。图库上报部分可见行时不再触发一次主动滚动。换结果集、手动缩放和滚轮操作会取消旧位置。检查 [AppKit 布局](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/NativePhotoGridLayout.swift)与[单元测试](../../../../../ImageGalleryTests/UI/Grid/NativeGridPanelAnchorTests.swift)。
- 初次试验的图片较大，在主样本总量限制下只生成了 34 张，滚动触底。正式用例改用小图，分开测中段与底部。触底后筛选压缩画布，允许更早的行进入视口，关闭时恢复原位置。筛选期间继续滚动时保留新位置。

### 面板内部

[面板滚动记录](../../../../../ImageGallery/UI/Components/PanelScrollMemory.swift)保留在当前窗口或查看会话中。恢复底部时需要等标题和条件摘要完成布局。早期只恢复绝对位置，重开时「更多筛选」偏移 26 pt，底部日期选项被裁切。详情面板复测包括滚动后重开、编辑备注、用工具栏收起及 Esc 返回图库。

### 实窗测量

下表为同一次实窗回归的结果。图库 6 列，打开筛选后单元格宽度从 200.499 pt 调整到 147.166 pt，关闭后恢复。前两组纵坐标为图库视口内偏移，后两组为屏幕坐标。

| 场景 | 起点 | 操作后 | 复测 |
|---|---|---|---|
| 中段两轮开合 | 第 13–18 张，167 pt | 第 13–18 张，128.5 pt | 两次均回到 167 pt，选中保持 |
| 底部开合 | 第 43–48 张，166.5 pt | 第 37–42 张，148 pt | 第 43–48 张，166.5 pt |
| 面板打开时主动滚动 | 第 13–18 张 | 第 19–24 张 | 关闭后仍为第 19–24 张 |
| 短窗筛选的「更多筛选」 | 693 pt | 滚动到 637 pt | 重开 637 pt，保持展开 |
| 短窗详情的评分控件 | 396 pt | 滚动到 236 pt | 重开 236 pt |

标准验收 accept-20261224-113316 通过 1349 项，失败 0 项，跳过既有 Time Machine 属性测试 1 项。图标扫描 515 个文件，调用位置、来源与名称数量不变。

实窗回归 18 项通过，另跑 SearchSuggestionTest 1 项通过。覆盖搜索输入、键盘选择建议及空结果、筛选宽度拖动、短窗、详情、窄窗返回及减少动态效果。截图记录关键状态，未逐帧测量转场性能。

- [图库原位](design-grid-anchor.png) · [筛选打开](design-grid-filter.png) · [两次关闭后](design-grid-restored.png)
- [筛选滚到底部](design-filter-scrolled.png) · [筛选重开](design-filter-reopened.png) · [详情重开](design-details-reopened.png)

## DS-07.3 缩放与切换

2026-12-24，macOS 简中深色，1470 × 923 pt 正式窗口，隔离图库。三张图片为同一图案的副本，以标题序号和导航按钮区分位置。不同类型的素材另用混合序列核对详情文件名。

| 连续操作 | 窗口与工具栏 | 画布反馈 |
|---|---|---|
| [连续放大两档](design-zoom-156.png) | 1 / 3，滑杆 1.5625 | 提示取整为 156% |
| [右、右、左](design-zoom-switched.png) | 2 / 3 → 3 / 3 → 2 / 3，倍率保持，滑杆中心偏差不超过 1 pt | 不沿用上一张的提示 |
| [连续缩小两档](design-zoom-fit.png) | 2 / 3，滑杆 1，减号停用 | Fit 与 156% 提示中心偏差不超过 1 pt，随后自动隐藏 |

[缩放逻辑](../../../../../ImageGallery/Features/PhotoViewer/ViewModels/PhotoDetailViewModel+Zoom.swift)在缩小时同步约束平移，1:1 模式按视口和预览尺寸更新滑杆。捏合使用起始倍率、起始偏移和同一指针锚点。提示只在显隐时淡入淡出，数字跟随当前状态。首轮固定宽度后辅助功能值为空，改由可见文字提供读值，复测通过。

[单元测试](../../../../../ImageGalleryTests/Presentation/Viewer/PhotoViewerZoomTests.swift)等三组共 23 项通过，含 50 轮倍率反向切换。[查看器实窗测试](../../../../../ImageGalleryUITests/Viewer/ImmersiveViewTest.swift)四项通过，覆盖首档提示、滑杆键盘边界、连续缩放切换和箭头、按钮、横向滑动导航。[混合素材往返](../../../../../ImageGalleryUITests/Viewer/MixedViewerSequenceTests.swift)一项通过。未实测物理触控板捏合或逐帧耗时。

## DS-07.4 查看器往返

2026-12-24，macOS 简中，隔离图库。[实窗用例](../../../../../ImageGalleryUITests/Viewer/SharedTransitionUITest.swift)对照双击、工具栏返回、Return 与 Esc。[转场宿主](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainContent/Session/PhotosMainContentView+SharedTransition.swift)按剩余距离调整飞行时间。[状态测试](../../../../../ImageGalleryTests/UI/PhotoViewerSharedTransitionGeometryTests.swift)核对返回途中迟到的布局和位图不会改写画面。

| 操作 | 实窗观察 |
|---|---|
| 双击打开 → 工具栏返回 | 第一轮出现中间帧并反向返回。缩略图左上角 (210, 99) pt，尺寸 203.332 × 230.332 pt，返回前后相同 |
| 原选择按 Return → Esc | 第二轮重新测量，出现中间帧。返回同一矩形，两轮均保留单选和键盘焦点 |
| 打开过半按 Esc → 缩回途中按 Return | 第一轮进入反向，第二轮记录 resumed=true 并继续放大。落位后覆盖层隐藏，最终 Esc 后起点、终点和覆盖层均清空 |
| Markdown 与减少动态效果 | Markdown 记录双向转场。减少动态效果下连续两轮打开、返回及筛选开合均跳过飞行，缩略图中心偏差不超过 2 pt |

只有中断用例通过 Debug 参数把全程飞行延至 4 秒，便于自动化在中间帧触发按键。其他用例沿用 280 ms 配置。日志区分覆盖层本轮曾经绘制与当前是否可见，截图只记录关键帧，不作帧率测量。

换图用例最初按辅助功能枚举顺序取图，遇到空布局节点。改用文件名定位，并核对素材 ID 与标题序号。打开第一张，按右方向键切到 2 / 3，Esc 后第二张仍在 (417.5, 99) pt，保留选中和键盘焦点，没有上一张的转场端点。

定向测试共通过 19 项单元测试和 9 项实窗测试，其中换图用例修正定位后单独复跑通过。

[打开途中](design-flight-forward.png) · [反向途中](design-flight-reverse.png) · [最终返回](design-flight-returned.png) · [换图后返回](design-flight-new-selection.png)

## DS-07.5 异步反馈

2026-12-24，macOS 简中深色，隔离图库。[两组实窗用例](../../../../../ImageGalleryUITests/Regression/AsyncFeedbackUITest.swift)对同一份音频样本执行相同的操作。两组分别使用进程内的普通和减少动态效果参数。播放失败由测试钩子注入，加载延长 2 秒便于检查。此延时仅用于测试，未修改系统偏好。

| 状态 | 普通 | 减少动态效果 | 核对结果 |
|---|---|---|---|
| 删除确认 | [弹窗](design-async-normal-dialog.png) | [弹窗](design-async-reduced-dialog.png) | Esc 取消后素材仍在，重新打开后可确认 |
| 消息中心 | [消息](design-async-normal-messages.png) | [消息](design-async-reduced-messages.png) | Esc 关闭后重开，撤销仍可用。执行后恢复一项，原撤销按钮消失 |
| 播放失败 | [失败](design-async-normal-error.png) | [失败](design-async-reduced-error.png) | 显示重试与外部打开，播放禁用，无加载指示 |
| 重试加载 | [加载](design-async-normal-loading.png) | [加载](design-async-reduced-loading.png) | 失败提示退出，指示器占用波形位置，文件名保持可读 |
| 再次就绪 | [就绪](design-async-normal-ready.png) | [就绪](design-async-reduced-ready.png) | 进度指示和错误均消失，播放按钮恢复可用，矩形与失败前一致，保持暂停 |

[消息调度](../../../../../ImageGallery/Presentation/ViewModels/Content/ContentViewModel+Toast.swift)按原消息 ID 处理关闭，撤销同步产生的新消息不会被上一条的关闭事件移除。[播放会话](../../../../../ImageGallery/Features/PhotoViewer/Playback/MediaPlaybackSession.swift)和[图片加载](../../../../../ImageGallery/Features/PhotoViewer/ViewModels/PhotoDetailViewModel+ImageLoading.swift)在收到重试时立即退出失败状态，同一次失败只接受一次重试。图片解码没有连续进度，移除固定百分比，用最终预览就绪状态控制转场交接。

最终定向复测通过 55 项单元测试和 12 项实窗测试。除表中两组流程外，还覆盖加载中关闭、切走和三次往返，视频重试恢复播放，6 秒后打开消息中心撤销、删除确认键盘路径、缩放切换及共享转场。图片失败重试通过单元测试验证，未在实窗注入图片解码失败。截图来自首轮音频和弹窗测试，后续图片加载调整后同组复测通过。
