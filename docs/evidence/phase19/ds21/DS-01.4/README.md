# DS-01.4 · 材质回退

2026-12-18 · [主计划](../../../../plans/master-plan.md#ds21) · [规范](../../../../design/design-system.md) · [明暗与辅助显示对照](compare.html)

基于 35f3dade，macOS 27.3 arm64，Debug 正式应用、简中、2×。每次启动建立隔离图库，导入三张蓝橙几何图。仅导出目标窗口或消息容器。普通、减少透明度、增强对比度各覆盖深浅外观。[测试源码](../../../../../ImageGalleryUITests/Regression/MaterialFallbackUITest.swift)为每种组合独立启动，避免在同一图库中重复导入。

## 取舍

- [原搜索浮层](../DS-01.3/refinement/search-initial.png)使用常规材质，依赖背后的内容。首轮尝试在材质上叠 92% 暖灰。以纯黑为极端背景，浅色次文字估算为 4.36∶1。最终[普通反馈](../../../../../ImageGallery/UI/Components/Feedback/FeedbackSurface.swift)使用 96% 暖灰，投影只作用于背景。关键错误始终用不透明底，再叠 6% 风险色。保留外部工作区遮罩。
- [统一规则](../../../../../ImageGallery/UI/DesignTokens/Base+Effects.swift)让辅助显示下的消息、查看器提示和缩略图标记使用不透明底。两项同时开启沿用增强边界。胶片栏共用规则，保持现有隐藏状态。[消息内容区](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Feedback.swift)覆盖系统弹出层底色，系统仍负责箭头及外部投影。
- [短弹窗和长表单](../../../../../ImageGallery/UI/Components/Dialogs/AppDialog.swift)保留原有不透明正文和操作区，仅调整分隔线。保留操作居中、Esc 和默认动作。
- [系统通知](../../../../../ImageGallery/App/AppDelegate+Lifecycle.swift)在 NSWorkspace 的通知中心注册和释放。SwiftUI 视图同时读取系统环境值。调试启动参数只接受[隔离测试](../../../../../ImageGallery/Core/Runtime/AppRuntimeEnvironment.swift)传入的偏好，不改写用户设置。

## 对比度与复测

[合成测试](../../../../../ImageGalleryTests/UI/SidebarStyleTests.swift)以 sRGB 分量叠加后线性化，分别检验纯白和纯黑背景。普通次文字最低约 4.77∶1，错误底上的次文字最低约 4.77∶1，风险文字最低约 5.45∶1。这是色板模型，系统材质及文字抗锯齿按实窗另验。[分支测试](../../../../../ImageGalleryTests/UI/FeedbackPresentationTests.swift)覆盖两项偏好的四种组合和边界宽度顺序。

在仓库根执行以下命令。打开搜索后按 Esc，进入查看器放大一次，返回图库后将一张测试图片移至回收站，打开消息并撤销，确认同一图片再次出现。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination platform=macOS \
  -parallel-testing-enabled NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
  -only-testing:ImageGalleryTests \
  -only-testing:ImageGalleryUITests/LightMaterialFallbackUITest \
  -only-testing:ImageGalleryUITests/LightOpaqueFallbackUITest \
  -only-testing:ImageGalleryUITests/LightContrastFallbackUITest \
  -only-testing:ImageGalleryUITests/DarkMaterialFallbackUITest \
  -only-testing:ImageGalleryUITests/DarkOpaqueFallbackUITest \
  -only-testing:ImageGalleryUITests/DarkContrastFallbackUITest
```

辅助显示对照使用应用进程内模拟。未切换系统设置，未实测运行中的系统偏好切换、系统弹出层外缘或多语言。严重存储错误以组件及色板规则验证，未制造真实存储故障。

## 背景穿透检查

标准窗 1470 × 923 pt 的搜索面板主要覆盖空白画布。改用 1470 × 500 pt 短窗，放大缩略图四档并断言第三张图片与输入框相交。对照页使用短窗搜索及标准窗的确认弹窗和消息内容区。消息截图仅截取辅助功能容器，系统弹出层边缘的留白可能不同。

下表记录搜索标题右侧空白区的 R、G、B 通道极差。用 NSBitmapImageRep 读取 2940 × 1000 px 原图并转为 sRGB，每通道按 0–255 四舍五入。左上为原点，y = 450，x 从 1500 到 1980，每 2 px 取一点，共 241 点。在 y = 310 的相同列可见蓝、橙、画布三个背景。此处测量背景色的变化，文字对比度单独计算。

| 外观 | 普通 | 减少透明度 | 增强对比度 |
|---|---|---|---|
| 浅色 | [0 / 0 / 1](light-material-search.png) | [0 / 0 / 0](light-opaque-search.png) | [0 / 0 / 0](light-contrast-search.png) |
| 深色 | [2 / 2 / 1](dark-material-search.png) | [0 / 0 / 0](dark-opaque-search.png) | [0 / 0 / 0](dark-contrast-search.png) |

普通模式允许少量背景色变化。两种辅助显示的采样范围内没有测到背景穿透。系统原生 sheet 的遮罩和消息箭头仍由 macOS 渲染。

## 验收记录

缩放提示采用短窗截图，125% 读数横跨蓝橙分界。首次采集时 XCTest 轮询接近 1.2 秒的展示时长，部分图错过提示。改为短间隔检查，并断言读数。标准窗口与短窗口都完成了删除确认、消息撤销与素材恢复。

Release 警告视为错误构建通过。XCTest 21 项通过，Swift Testing 1300 项中 Time Machine 属性检查按既有条件跳过 1 项。明暗三种材质组合共 6 项 UI 用例，另有撤销、消息历史、缩放、搜索焦点、重命名 5 项回归通过。重复运行同一用例只计一次。
