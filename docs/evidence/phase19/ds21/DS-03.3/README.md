# DS-03.3 · 光学居中

2026-12-19 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md) · [局部放大叠图](compare.html)

基于 6d6e59c5，macOS 27.3，简体中文，隔离图库，2× 屏幕。主窗口 1470 × 923 pt，设置 820 × 600 pt。用浅色原图叠加前后状态，深色复核调整后位置。参考线固定在调整后位置，关闭参考线可检查字形遮挡。

| 场景 | 调整前 | 浅色 | 深色 |
|---|---|---|---|
| 工具栏、侧栏与徽标 | [调整前](active-before.png) | [浅色](active-light.png) | [深色](active-dark.png) |
| 搜索 | [调整前](overlay-before.png) | [浅色](overlay-light.png) | [深色](overlay-dark.png) |
| 主窗口键盘移动 | — | [浅色](navigation-light.png) | [深色](navigation-dark.png) |
| 设置导航 | — | [浅色](settings-light.png) | [深色](settings-dark.png) |
| 设置键盘移动 | — | [浅色](focus-light.png) | [深色](focus-dark.png) |

## 测量

坐标以窗口左上角为原点。布局范围取自 XCTest 辅助功能元素。字形中心取 2× 原图中可见笔画外接框的两边中点，先排除背景、光标、焦点竖线和悬停动画。抗锯齿边缘可能影响半个像素，0.25 pt 差异不作进一步补偿。

| 对象 | 改造前 | 改造后 |
|---|---|---|
| 筛选按钮辅助功能边界 | 无徽标 14 × 14，带徽标 21 × 21 pt | 两种状态均为 32 × 32 pt，中心与消息按钮同在 y = 26 |
| 消息与筛选徽标 | 中心 y = 19 | 中心 y = 17，整体向右 1 pt、向上 2 pt，减少对主图标的遮挡 |
| 单个数字 1 | 笔画中心偏左 0.75 pt | 仅文字向右 0.5 pt，横纵误差均为 0.25 pt |
| 全部素材 | 图标中心 y = 111 | 图标上移 1 pt 至 y = 110，文字 110.25，计数 110 |
| 搜索 | 放大镜与占位文字中心均为 y = 429.25 | 保留原位，焦点与输入行为不变 |
| 设置侧栏 | 未单独采集 | 四行图标与标题中心相差不超过 0.5 pt，保留原位 |

[工具栏](../../../../../ImageGallery/UI/Components/Navigation/ToolbarIconStyle.swift)保留 16 pt 图标画布及悬停动效。筛选的 32 pt 范围放入按钮标签内。原辅助功能范围不能直接推断鼠标命中范围，故在[实窗测试](../../../../../ImageGalleryUITests/Regression/DesignSurfaceUITest.swift)中从左缘内侧 3.2 pt 点击，并在添加条件后复查边界。侧栏仅调整堆叠符号，28 pt 行高、计数和 2 pt 键盘焦点线保持原样。

## 验证范围

[徽标渲染测试](../../../../../ImageGalleryTests/UI/Chrome/ToolbarBadgeTests.swift)在透明画布外留检测区，检查 0、1、99、100、1000 的像素范围与封顶宽度。实窗使用单条消息和一个筛选条件，多位数字只做组件渲染检查。本轮未覆盖 1× 显示器及其他语言。

Release 严格构建通过。Debug 下 1308 项 Swift Testing（含 1 项 Time Machine 环境跳过）、21 项 XCTest，12 项 UI 测试零失败。覆盖筛选开合、搜索输入与建议、文字基线、明暗模式及主窗口和设置页键盘移动。
