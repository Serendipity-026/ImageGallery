# DS-04.2 · 选择控件

2026-12-19 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md)

基于 425e338d，macOS 27.3，简体中文。使用隔离图库和设置窗口，禁用组合在 Design Gallery 中复测。

| 场景 | 交互与验收 |
|---|---|
| [设置开关](selection-switch.png) | 文件名开关切换两次，值恢复，位置和尺寸不变。另验证图库中的文件名显示 |
| [标签单选](selection-radio.png) | 新建两个标签并同时选中，匹配条件出现。选择全部标签后，按上方向键切回任一标签，两个选项的选中值互斥 |
| [日期复选](selection-dates.png) | 起止日期独立启用。取消起始日期后，结束日期仍可用 |
| [鼠标选择](selection-pointer.png) · [键盘选择](selection-keyboard.png) | 点击浅色后按右方向键切到深色，再向左恢复。改造前焦点外框使辅助功能边界扩大至 216 × 38 pt，改用内部描边后始终为 206 × 28 pt |
| [禁用组合](selection-disabled.png) | 四类选择控件均保留位置和原选项，重新启用后可操作。分段项使用系统按钮的禁用处理，避免文字重复降透明度 |

## 混合值与验证边界

[批量详情](../../../../../ImageGallery/Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift)保留未选、部分、全选三种符号。菜单项向辅助功能提供对应的文字值。部分选中时点击会补齐，全部选中时点击会移除。通过[批量状态测试](../../../../../ImageGalleryTests/Presentation/Content/ContentViewModelBatchTests.swift)核对状态、符号和下一次操作，未实听 VoiceOver 播报。

[选择控件测试](../../../../../ImageGalleryUITests/Regression/SelectionControlsUITest.swift)覆盖真实设置和筛选操作。[组件展示页测试](../../../../../ImageGalleryUITests/Regression/DesignGalleryUITest.swift)比较禁用前后的边界与选中值。标签匹配单选已从筛选行内拆为独立视图，复测含标签的筛选面板和切换匹配方式。

Release 严格构建通过。Debug 下 Swift Testing 1310 项（含 1 项 Time Machine 条件跳过）、XCTest 21 项、UI 回归 11 项零失败。调整单选焦点后再次执行四项选择控件实窗测试，全部通过，截图取自末轮。
