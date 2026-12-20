# DS-04.5 · 素材控件

2026-12-20 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md)

基于 a146deea，macOS 27.3，简体中文。图库、查看器与详情操作使用隔离图库。进度反馈使用 Design Gallery 的固定样例。

## 验收场景

| 场景 | 操作与结果 |
|---|---|
| [深色详情](asset-inspector.png) · [网格](asset-grid.png) · [列表](asset-list.png) | 在查看器详情设置三星和蓝色色标，分别再次点击清除，然后重新设置。返回图库并切换到列表，两处状态与详情一致。列表再次点击第三颗星清除评分 |
| 多选 | 同时选中两张素材，调整评分和色标，第三张保持原值。混合评分直接应用目标值 |
| [标签](asset-tags.png) | 创建九个标签，在筛选与详情中展开和收起。切换标签不改变胶囊尺寸，显示名称保留原有辅助功能标签 |
| [确定进度](gallery-progress.png) | 以 62% 和长文件名检查轨道、数字与取消按钮。取消后恢复空闲态 |

主窗口截图为 2940 × 1846 像素，另见[浅色详情](detail-zh-Hans.png)。[色标布局测试](../../../../../ImageGalleryTests/UI/PhotoInfoInspectorPresentationTests.swift)验证 320 pt 面板排八列，300 pt 面板排四列。采用均分布局，避免增大触控区域后仅最后一个色标换行。组件展示窗截图为 1880 × 1384 像素，开启深色、增强对比度、窄版和减少动态效果。

[跨页面回归](../../../../../ImageGalleryUITests/Inspector/PhotoColorLabelUITest.swift)覆盖设置、清除和回显。[标签回归](../../../../../ImageGalleryUITests/Organization/TagTest.swift)按独立标识找到标签展开按钮，避免与路径行同名按钮混淆。

Release 严格构建通过。Debug 末轮 Swift Testing 1316 项（含 1 项 Time Machine 条件跳过）、XCTest 21 项和实窗测试 11 项，零失败。

## 验证边界

[评分规则](../../../../../ImageGallery/UI/Models/Selection/RatingChoice.swift)由[评分测试](../../../../../ImageGalleryTests/UI/RatingChoiceTests.swift)遍历未评、一至五星和混合值。窄网格折叠菜单复用规则，未单独点击该菜单。

[进度条](../../../../../ImageGallery/UI/Components/Feedback/MaterialProgressTrack.swift)与辅助功能使用相同的有效值。[反馈测试](../../../../../ImageGalleryTests/UI/FeedbackPresentationTests.swift)覆盖未知、非有限值、越界和取消状态。未实际发起图库备份或恢复，未实听 VoiceOver。
