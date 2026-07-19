# Photos 视觉基线清单（2026-07-17）

本清单是 Phase 6 / NP-606 的固定人工复核入口。截图由 `VisualBaselineScreenshotTest` 和 `ViewerVisualBaselineScreenshotTest` 生成，以目标 `XCUIElement` 窗口而非整个桌面为捕获对象，并保存在对应 `.xcresult` 附件中；大改后必须用相同 fixture、语言和状态重跑，禁止用临时截图替代基线。

## 固定环境

- macOS 26，使用项目 UI-test 启动窗口合同；对比时同时核对附件像素尺寸，系统显示缩放不变。
- fixture：`import-fixture-1.png` 至 `import-fixture-3.png`；当 bundle 只有 1×1 占位图时，自动生成 320×240 的确定性非私人几何图。
- 默认简体中文；语言 smoke 另跑 `zh-Hans`、`zh-Hant`、`en`。
- 外观矩阵：Aqua、Dark Aqua；辅助矩阵：Increase Contrast、Reduce Motion。
- 缩略图默认 200pt，侧栏展开，搜索为空，Inspector 初始关闭。

## 截图矩阵

| 附件名 | 状态 | 必查项 |
|---|---|---|
| `01-library-default` | Library，三图，无选择 | 侧栏宽度、网格密度、toolbar 分组、Search 响应宽度 |
| `02-library-selection` | 选中首图 | 3pt selection、一级动作启用、Delete 与 Search 分离 |
| `03-viewer` | 专用 fixture Viewer 启动路径打开首图 | Back/右侧按钮一致、图片居中、导航箭头静止态 |
| `04-viewer-inspector` | Viewer 打开 Inspector | Inspector 从 toolbar 下方开始、split divider、内容密度 |
| `05-settings` | 独立 Settings 窗口 | 系统 TabView/Form 密度、外观 segmented 入口可发现、无重复大标题、控件对齐 |
| `06-recently-deleted` | 最近删除空状态 | toolbar 模式不泄漏、空状态层级、系统背景 |
| `07-aqua` | 强制浅色外观 | 背景/侧栏/工具栏层级、图标对比度 |
| `08-dark-aqua` | 强制深色外观 | 无自制浅色底泄漏、禁用态仍可辨 |
| `09-increase-contrast` | Increase Contrast | AX 状态为 enabled；selection/focus 加粗、边界、文字对比仍明确 |
| `10-reduce-motion` | Reduce Motion | AX 状态为 enabled；共享动画 token 为 nil，稳定终态可捕获 |

## Photos 对标准则

- 使用系统 Toolbar、Search、TabView、Form、SplitView 和 material；不叠加自制玻璃底板。
- 一级图标共享 14pt / 16×16 画布与 32×32 命中单元；Menu indicator 隐藏。
- 组间只用系统间距，不使用竖线；Delete 与 Search 必须是独立背景。
- 最小窗口宽度下 Search 可压缩，低频动作留在 More，不允许 toolbar 覆盖或挤掉主内容。
- Reduce Motion 下状态立即到位；Increase Contrast 下 selection/focus/disabled 仍可辨认。

## 执行命令

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination 'platform=macOS' \
  -only-testing:ImageGalleryUITests/VisualBaselineScreenshotTest \
  -only-testing:ImageGalleryUITests/ViewerVisualBaselineScreenshotTest \
  -only-testing:ImageGalleryUITests/Phase6AppearanceBaselineTest \
  -only-testing:ImageGalleryUITests/Phase6LocalizationSmokeTest \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_toolbarSearchAndMoreRemainUsableAcrossMinimumWidth
```

完成一次基线后，在主计划第 7 节记录 `.xcresult` 路径、日期、系统版本以及差异结论。
