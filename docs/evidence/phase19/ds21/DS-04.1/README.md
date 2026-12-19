# DS-04.1 · 按钮族

2026-12-19 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md)

基于 1e94b041，macOS 27.3，简体中文。正式界面使用隔离图库。组件展示页单独模拟禁用、加载、增强对比度与减少动态效果。

| 场景 | 验收要点 |
|---|---|
| [导入确认](web-image.png) · [提交与取消](gallery-dialog.png) | 暖棕实底与中性轮廓使用相同的 8 pt 连续圆角、12 pt 水平内边距和 28 pt 最小高度，操作组保持居中 |
| [删除确认](delete.png) | 风险文字区分删除与取消。Return 不触发删除，Escape 保留素材 |
| [工具栏与面板](active-light.png) | 消息和筛选按钮 32 × 32 pt，筛选图标边缘外仍可点击。面板关闭按钮 24 × 24 pt |
| [正常](gallery-light.png) · [禁用](gallery-disabled.png) | 切换禁用时测量同一按钮的矩形，位置与尺寸保持不变 |
| [加载](gallery-progress.png) | 深色、增强对比度、窄版及减少动态效果组合下，原文字保留布局空间，加载时按钮禁用，取消后恢复。相邻风险操作位置不变 |

[共用样式](../../../../../ImageGallery/UI/Components/FormActionButton.swift)使用内描边，按压反馈不会撑大命中区。[角色映射](../../../../../ImageGallery/UI/Components/Dialogs/SheetActionStyle.swift)保留调用处的 Button 语义与快捷键。Safari 安装页的重新检查按钮已接入加载反馈。加载持续时间由实际检查决定，固定加载态截图来自组件展示页。

[尺寸测试](../../../../../ImageGalleryTests/UI/Chrome/ActionButtonLayoutTests.swift)使用 NSHostingView 对四种强调方式和三种文本长度分别测量正常、禁用、加载状态。[实窗测试](../../../../../ImageGalleryUITests/Regression/DesignGalleryUITest.swift)检查禁用、加载与恢复时的边界，另由筛选、导入和回收站回归验证实际点击及键盘行为。

Release 严格构建通过。Debug 下 Swift Testing 1309 项（含 1 项 Time Machine 条件跳过）、XCTest 21 项。两轮 UI 回归分别运行 8 项和 6 项，去重后 12 项均通过。
