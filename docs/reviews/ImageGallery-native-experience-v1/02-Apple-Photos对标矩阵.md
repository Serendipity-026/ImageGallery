# 02 · Apple Photos 对标矩阵（S1，代码证据版）

> 状态标记：✅ 已实现（有源码证据） / ◐ 部分实现 / ❌ 未实现 / — 不适用 / ⏳ 待实测（需运行时确认）。
> 本表只写「已证实」与「待实测」；未实测的 Apple Photos 对比行为一律标 ⏳，不作伪结论。

## 1. 窗口 / 侧边栏 / 导航（P0）

| 场景 | 任务书核查点 | 状态 | 证据 / 说明 |
|---|---|---|---|
| 初始打开 | 窗口尺寸、工具栏、左侧导航、首屏稳定 | ⏳ | 窗口身份 `MainWindowScenePolicy.windowIdentifier`；恢复行为待录屏 |
| 显示/隐藏侧边栏 | 按钮位置跟随系统布局（REQ-01） | ◐ | `PhotosSidebar` + `NavigationSplitView`；「无闪跳/无硬编码坐标」待录屏 |
| 调整窗口宽度 | 网格自动改列数、选中/滚动不突变 | ◐ | `NativePhotoGridColumnPolicy` 保列数契约；滚动/选中保持待实测 |
| 全屏/分屏/多显示器 | 布局稳定 | ⏳ | 未在本环境运行 |

## 2. 图库网格 / 缩略图尺寸（P0）

| 场景 | 任务书核查点 | 状态 | 证据 / 说明 |
|---|---|---|---|
| Item ID 稳定 | 与内容加载状态分离、排序/过滤后对应正确资产 | ✅ | `PhotoFileIdentity` + 轻量刷新版本号（`NativePhotosCollectionGrid` 只在集合 revision 变化时重建 ID/map） |
| 列数/间距/行高一致 | 窗口变化一致、无大面积重算 | ✅ | `NativePhotoGridFlowLayout` 固定 spacing/inset + `shouldInvalidateLayout(forBoundsChange:)` 仅宽度变化触发 |
| Cell 复用与资源释放 | 复用机制、离屏释放高成本资源 | ✅ | `NativePhotoCollectionItem: NSCollectionViewItem`（原生复用） |
| 缩略图尺寸滑块 | 连续调整、细粒度拖动 | ❌ | **已移除连续 Slider**，改为五档离散（`ThumbnailDensity.swift` 注释）；见 REQ-02 分歧 |
| 调整尺寸保持锚点 | 不重置到顶部、保持视觉锚点 | ⏳ | 离散档位切换的重排锚点待实测 |
| 改尺寸不丢选中/焦点/过滤/相册 | 状态保持 | ⏳ | `SelectionState` 独立建模，理论可保；实际切换档位的保持待实测 |
| 缩略图质量/缓存键 | 按目标尺寸/显示缩放/颜色/方向 | ✅ | `ThumbnailRenderConfiguration` + 缓存键含目标像素尺寸 |
| 请求优先级/取消 | 可见 > 邻近 > 远端、旧任务不淹新任务 | ✅ | `ThumbnailRequestPipeline`、前台优先解码名额（见 ARCHITECTURE 性能节） |
| 排序/分组增量更新 | 不清空重建闪屏 | ✅ | AppKit grid 仅集合 revision 变化时重建；`PhotoStats.groupByDate` |
| 横竖幅裁切/留白 | 策略明确 | ✅ | `NativePhotoContentGeometry.fittedRect`（aspect-fit） |

## 3. 选择模型 / 焦点 / 框选（P0）

| 输入 | 任务书预期 | 状态 | 证据 / 说明 |
|---|---|---|---|
| 普通单击 | 选中 + 键盘焦点 | ✅ | `NativePhotoCollectionView` 原生单击选择 + `acceptsFirstMouse` |
| Command+单击 | 增/减选中集 | ◐ | `MultiSelectMath`；顺序/锚点细节待 UI 矩阵实测 |
| Shift+单击 | 按稳定排序 + 范围锚点连选 | ◐ | 范围锚点建模在 `SelectionState`；过滤/排序后范围待实测 |
| 空白点击 | 按规则取消/保留 | ◐ | 有取消选择语义，具体规则待实测 |
| 拖拽框选 | 跟手矩形、命中实时更新 | ✅ | 原生 marquee；UI 测试经 `UITestMarqueeBridge` 已验证命中计数 |
| 边缘自动滚动 | 平滑、可控制 | ⏳ | 待实测 |
| 方向键 | 视觉布局移动焦点 | ◐ | `NativePhotoCollectionView` 键盘转发；离屏/选中一致性待实测 |
| Enter/Space/⌘A/Esc | 进入预览/全选/退出 | ✅ | `MainWindowFocusedActions` 统一路由；Space 在网格 / 列表 / 窗口级三层入口统一走 Quick Look（2026-11-17，共享 `QuickLookSelectionResolver`），且已接成 toggle（可见→关闭，共享 `QuickLookTogglePolicy`）；Return/双击打开 viewer；⌘A/Esc 待完整矩阵实测 |

**强制检查（选中/焦点/锚点/排序四者独立建模）**：✅ `SelectionState` 为独立 `nonisolated struct`
（`Presentation/State/SelectionState.swift:30`），不依赖 cell 局部布尔。

## 4. 单图浏览 / 切换 / 缩放 / 返回（P0）

| 场景 | 任务书核查点 | 状态 | 证据 / 说明 |
|---|---|---|---|
| 打开不丢来源相册/滚动/选中 | 状态保持 | ◐ | `scrollAnchorPhotoID` 返回定位；滚动位置精确保持待实测 |
| 快速切换以最新为准 | 旧图异步结果不覆盖新图 | ✅ | `PhotoDetailViewModel` 版本号/请求取消（见近期 `consumeSwipe` 与预取取消收口） |
| Fit/100%/缩放 | 策略明确 | ✅ | 双击围绕指针缩放；浏览预览上限 2048px（`ARCHITECTURE.md` §7） |
| 平移跟手 | 无滞后 | ⏳ | 待实测 |
| 快速开关动画可中断 | completion 不覆盖新态 | ✅ | `Animations.resolved` + 可中断过渡（`PhotoViewerZoomFeedbackView`） |
| 缓存/预取/EXIF 方向 | 正确 | ✅ | `PhotoViewerImageRequest` + 相邻预取取消 + `PhotoEXIFReader` |
| 原图 vs 缩略图比例/方向 | 一致 | ◐ | 有 EXIF 处理；色彩/比例实测一致性待采样 |

## 5. 菜单 / 快捷键 / 右键 / 系统集成（P1）

| 场景 | 状态 | 证据 / 说明 |
|---|---|---|
| 菜单分组与命令统一 | ✅ | `MainWindowFocusedActions` 单一命令边界；`ImageGalleryApp+MenuCommands` |
| 剪切/复制/撤销/全选/删除/搜索 | ✅ | 撤销 `ImageGalleryUndoManager`；复制 `Copy` |
| 右键仅展示允许操作 | ✅ | `NativePhotoContextMenuActions` 按上下文 |
| Dock/分享/拖入拖出/Quick Look | ✅ | 分享/Finder 走 AppKit 桥；Quick Look 已接 `QLPreviewPanel`（空格键，2026-11-17） |
| SF Symbols/tooltip/VoiceOver 标签 | ✅ | `Typography`/`Copy` + AX 标签（NP-1408 人工听读已取消） |

## 6. 导入 / 文件引用 / 数据安全（P0）

| 场景 | 状态 | 证据 / 说明 |
|---|---|---|
| 导入复制/移动/引用模式明确 | ✅ | `PhotoStorage` 复制到托管目录（`ARCHITECTURE.md` §6.2） |
| 导入可取消/重试/重复提示 | ✅ | `ImageImporter` + `ImportViewModel` + 取消/替换防护 |
| 大批量导入 UI 可浏览 | ⏳ | 任务隔离设计在，实测吞吐待采样 |
| 沙盒 bookmark / 资源释放 | ✅ | `SecurityScopedBookmark` |
| 外部文件移动/断开/重连 | ✅ | `PhotoRelinkingService` + `PhotoFileReferenceIndex` + 缺失标注 |
| 删除/移除/废纸篓/彻底删除分层 | ✅ | `RecycleBinService`（软删 `trashedAt`）+ staging 永久删除 + 确认弹窗 |
| 不可逆动作确认/撤销 | ✅ | 永久删除要求显式确认；撤销走 `ImageGalleryUndoManager` |
| RAW+JPEG 配对语义 | ❌/— | 源码无配对资产建模，`Photo` 为单文件实体；任务书 §4.7 的「双格式删除」**未实现**，需确认是否属批准范围 |

## 7. 动效 / 指针 / 手势（P0）

| 场景 | 状态 | 证据 / 说明 |
|---|---|---|
| 动效层级一致 | ◐ | `Animations.resolved` 统一入口；各场景层级一致性待录屏 |
| 高频操作无阻塞长动画 | ✅ | 缩放/选择走即时反馈路径 |
| 可中断、无过期 completion | ✅ | 近期查看器切换收口 |
| Reduce Motion 降级 | ✅ | `AccessibilityDisplayPreferencePolicy` |
| 触控板惯性/捏合 vs 滚轮职责 | ◐ | 滑动翻页已合并为一次（`consumeSwipe`）；捏合缩放待实测 |

## 8. REQ-01 / REQ-02 / REQ-03 专项结论

| ID | 结论 | 建议 |
|---|---|---|
| REQ-01 侧边栏按钮联动 | ◐ 依赖系统布局，理论满足；「无闪跳/无硬编码」待录屏 | 运行时录屏确认 |
| REQ-02 连续滑块 | ❌ 已被离散替代（有意移除）；2026-11-17 扩为 5 档 110/142/175/207/240 | ✅ 已拍板：接受离散（更贴近 Photos） |
| REQ-03 单选/⌘/Shift/框选 | ◐ 核心机制已实现并有 UI 测试；边界语义待完整矩阵实测 | 补充选择矩阵实测 |
