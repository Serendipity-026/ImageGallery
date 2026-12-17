# 设计系统 2.0 · 全局视觉验收

2026-12-17 · NP-1906 · [规范](../../../design/design-system.md) · [迁移清单](../component-migration/README.md) · [证据索引](../README.md)

macOS 27.3（26C62），arm64。使用隔离图库、Debug 应用和 XCUITest。尺寸使用逻辑点。第一轮检查迁移后的正式页面，第二轮复核动作色、筛选布局与重启行为。仅归档测试窗口，不收录桌面截图。

## 链接文字对比度

原测试按焦点边框的 3∶1 检查同一颜色。深色增强对比度工具区上的链接只有 3.83∶1。现按普通文字 4.5∶1 检查，保持侧栏品牌色不变。共享动作色也影响确认按钮、焦点和滑块，按钮前景另测浅色白字及深色黑字。

| 外观 | 动作色 sRGB | 默认背景最低值 | 叠加状态最低值 |
|---|---|---:|---:|
| 浅色 | (0.480, 0.290, 0.180) | 5.87∶1 | 4.70∶1 |
| 深色 | (0.930, 0.710, 0.570) | 6.24∶1 | 4.59∶1 |

由 SidebarStyleTests 使用生产色值进行 sRGB 合成后计算相对亮度。两种外观 × 两种对比度 × 工具区与画布 × 默认、悬停、按压、选中、强选中，共 40 组。未对照片、半透明材质或抗锯齿文字像素作统一达标推断。

## 第一轮 · 正式页面

16 项界面测试通过。下图记录动作色调整前的布局，图库在各次启动时导入样例，数量会增加。比较控件位置、层级和可见范围时，不将素材数量变化计入布局偏移。

| 维度 | 实窗证据 | 结果 |
|---|---|---|
| 1470 × 923 | [浅色图库](07-aqua.png) · [深色图库](08-dark-aqua.png) · [浅色音频](audio-light.png) · [深色音频](audio-dark.png) | 两种外观下播放按钮均在窗口内且可点击，设置关闭再打开后保留外观选择 |
| 690 × 500 | [展开侧栏](design-narrow.png) · [隐藏侧栏](design-narrow-hidden.png) | 网格保留至少 500 pt 宽。查看器详情退出后选中项保留，缩略图位置、宽高误差均不超过 1 pt |
| 1470 × 500 | [短窗筛选](design-short-filter.png) | 内容滚动时保存按钮纵向变化不超过 1 pt，能打开表单并用 Esc 返回 |
| 760 × 500 | [视频与详情](design-playback-compact.png) | 播放、静音、音量及进度条位于画布内，静音按钮至少 24 pt |
| 主窗口语言 | [简体中文](design-empty-zh-Hans.png) · [繁体中文](design-empty-zh-Hant.png) · [英文](design-empty-en.png) | 核对文件菜单、空状态引导和导入按钮，英文侧栏项目名称完整显示 |
| 辅助功能 | [增强对比度](09-increase-contrast.png) · [减少动态效果](10-reduce-motion.png) | 验证应用内覆盖参数和选中状态。真实 Tab → 空格可触发缺失媒体的外部打开请求 |
| 页面连续性 | SharedTransitionUITest、MarkdownTransitionUITest、SidebarGridResizeTest | 双击与 Return 均有转场端点和中间帧。图片、Markdown 返回时启动反向转场。侧栏开合后单元格宽度恢复 |

## 动作色调整后的实窗复核

| 筛选面板 | 浅色 | 深色 | 媒体类型排布 |
|---|---|---|---|
| 简体中文 | [浅色](design-filter-zh-Hans-light.png) | [深色](design-filter-zh-Hans-dark.png) | 单行 5 项 |
| 繁体中文 | [浅色](design-filter-zh-Hant-light.png) | [深色](design-filter-zh-Hant-dark.png) | 单行 5 项 |
| 英文 | [浅色](design-filter-en-light.png) | [深色](design-filter-en-dark.png) | 两行 3 + 2 项 |

六种组合逐项断言按钮可点击、位于面板内且互不重叠，Esc 可关闭。正式应用另核对[批量重命名错误与居中操作](design-rename-invalid.png)、设置四页切换、空格重试、Command-F 和搜索建议进入查看器后返回。搜索菜单和已选条件改用项目及标签的显式 ID，原 Debug 增量构建目录中复现的 Folder 标识推断错误已消除。

[组件浅色](gallery-light.png) · [深色](gallery-dark.png) · [增强对比度与紧凑布局](gallery-contrast.png)来自独立展示页。Tab、Shift-Tab、Esc、禁用、错误和恢复在展示页验证。减少动态效果在正式页面连续往返两次，检查无飞行动画及网格位置偏移不超过 2 pt。

## 窄窗重启后列宽恢复

[首次宽窗](design-wide-before.png) → [窄窗重启](design-narrow-between.png) → [再次宽窗](design-wide-after.png)

首次回归失败。1470 pt 窗口恢复后仍沿用 690 pt 窗口的两列布局，辅助功能快照显示单元格宽达 613.5 pt。AppKit 的窗口宽度与网格可用宽度可能分步更新，原逻辑将这次变化视为侧栏开合。

网格现记录选定列数时的可用宽度。增幅超过侧栏宽度上限 420 pt，且单元格超过目标宽度的 1.25 倍时，允许重新计算列数。面板动画期间仍锁定列数。修正后重启用例恢复原估算列数和单元格宽度（误差不超过 1 pt）。侧栏连续缩放、窄窗详情返回、减少动态效果往返及 23 项网格单元测试均通过。此用例覆盖指定尺寸与默认密度，不外推至所有缩放档位。

## 结论与边界

本次定向验收累计通过 60 项单元测试及 24 项去重界面测试，包含修正后复测。标注合成、保存、撤销注册及保存失败回滚在单元层验证。未执行标注绘制到保存的完整实窗操作、VoiceOver 逐项朗读、系统级减少透明度切换或动态录屏逐帧评审。使用测试素材，未访问个人图库。后续 06 检查列表与批量整理，NP-1912 仍需真实素材和全量回归。

## 复跑

在项目根目录运行。需开启键盘导航，宽窗重启用例需至少 1000 pt 可用宽度。测试会启动和关闭应用，运行前保存工作。不同于全量回归，下列范围只包含本次定向用例。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -configuration Debug -destination platform=macOS -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/DesignTokensP5Tests \
  -only-testing:ImageGalleryTests/MarkupPersistenceTests \
  -only-testing:ImageGalleryTests/MarkupServiceTests \
  -only-testing:ImageGalleryTests/NativePhotoGridColumnPolicyTests \
  -only-testing:ImageGalleryTests/Phase6PresentationPolicyTests \
  -only-testing:ImageGalleryTests/SidebarStyleTests \
  -only-testing:ImageGalleryUITests/CompactVideoPlaybackUITest \
  -only-testing:ImageGalleryUITests/DarkPlaybackAppearanceTests \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_batchRenameValidatesInputAndCancels \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_settingsInformationArchitectureKeepsEachTabFocused \
  -only-testing:ImageGalleryUITests/LightPlaybackAppearanceTests \
  -only-testing:ImageGalleryUITests/LocalizedFilterPanelUITest \
  -only-testing:ImageGalleryUITests/MarkdownTransitionUITest \
  -only-testing:ImageGalleryUITests/NarrowLibraryWindowTest \
  -only-testing:ImageGalleryUITests/NarrowLibraryWindowTest/test_returnFromViewerDetailsRestoresNarrowLibraryGeometry \
  -only-testing:ImageGalleryUITests/Phase6AppearanceBaselineTest \
  -only-testing:ImageGalleryUITests/Phase6LocalizationSmokeTest \
  -only-testing:ImageGalleryUITests/PlaybackExternalKeyboardTests \
  -only-testing:ImageGalleryUITests/PlaybackRecoveryKeyboardTests \
  -only-testing:ImageGalleryUITests/ReducedMotionTransitionUITest \
  -only-testing:ImageGalleryUITests/SearchSuggestionTest \
  -only-testing:ImageGalleryUITests/SearchTest/test_commandF_focusesToolbarSearchField \
  -only-testing:ImageGalleryUITests/SharedTransitionUITest \
  -only-testing:ImageGalleryUITests/ShortWindowFilterUITest \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_sidebarVisibilityContinuouslyResizesPhotoCell \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_wideGridRecoversAfterNarrowRelaunch
```
