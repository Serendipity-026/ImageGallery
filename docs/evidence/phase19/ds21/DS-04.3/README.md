# DS-04.3 · 输入与编辑

2026-12-19 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md)

基于 b04e0fa7，macOS 27.3，简体中文，隔离图库。实窗截图和输入法协议测试分开验收。

| 场景 | 检查内容 |
|---|---|
| [初始搜索](search-initial.png) | 放大镜与占位文字分列，空值时没有清除按钮。Command-F 后可直接输入 |
| [无匹配结果](search.png) | 清除按钮与文字中心线偏差不超过 5 pt。输入 trip type:image 后清词保留 type:image，再清条件可直接继续输入 |
| [评分菜单](search-rating.png) | 搜索 trip 后选未评分，再选不限评分，条件消失，搜索词保持不变 |
| [重命名空值](rename-empty.png) · [无效模板](rename-invalid.png) · [恢复有效](rename.png) | 空值禁止提交。输入 / 时提示在输入框和操作区之间，面板随内容增高。改为有效模板后恢复预览与提交 |

## 组合输入与快捷键

[协调器测试](../../../../../ImageGalleryTests/UI/Chrome/ToolbarSearchFieldCoordinatorTests.swift)使用 NSTextView 建立标记范围。在“图”后组词时，编辑器显示“图ku”，查询仍是“图”。界面同步保留选区，上下方向键、回车和 Escape 均不触发搜索命令。确认“库”后查询变为“图库”，下一次回车提交一次。

[搜索实窗测试](../../../../../ImageGalleryUITests/Library/SearchTest.swift)覆盖复制、粘贴、删除、撤销、两次 Escape、结果导航、菜单与清除。音视频详情备注编辑时检查快捷键不触发播放。未切换系统输入源实测拼音候选窗，未实听 VoiceOver。

[新建标签](create-tag.png)复核深色表单的占位文字和编辑焦点。部分截图保留了光标旁的系统输入源临时浮标，可能遮住错误图标或预览附近的小块区域。

Release 严格构建通过。Debug 最终一轮 Swift Testing 1311 项（含 1 项 Time Machine 条件跳过）、XCTest 21 项、实窗测试 15 项，零失败。
