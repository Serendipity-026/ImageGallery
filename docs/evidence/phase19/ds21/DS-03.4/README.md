# DS-03.4 · 弹窗比例

2026-12-19 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md) · [交互对比](compare.html)

基于 925faac4，macOS 27.3，简体中文，2× 屏幕。使用隔离图库，窗口高 500 pt。拖动滑块可查看同场景改造前后，长正文和长表单则对照滚动起点与终点。

## 实窗结果

| 场景 | 观察结果 | 截图 |
|---|---|---|
| 键盘快捷键 | 690 pt 宽窗口中，弹窗从工具栏下方 52 pt 处开始。原高度 480 pt，底部超出窗口 32 pt。现为 420 pt，底部余 28 pt | [前](shortcuts-before.png) · [后](shortcuts.png) |
| 新建智能文件夹 | 高度从 420 pt 收到 400 pt，筛选条件分隔线合并到组间 24 pt 内。名称、图标、条件与创建操作可见 | [前](smart-before.png) · [后](smart.png) |
| 导入确认 | 420 pt 宽，按钮整体居中。取消第一条后可以继续处理下一条 | [前](web-image-before.png) · [后](web-image.png) |
| 单项重命名 | 1470 pt 宽窗口中，弹窗宽 440 pt。空白高 184 pt，报错高 201 pt，单条预览高 230 pt。错误紧随输入框，修改后恢复应用按钮 | [空白](rename-empty.png) · [原错误](rename-invalid-before.png) · [新错误](rename-invalid.png) · [预览](rename.png) |
| 多项重命名 | 690 × 500 pt 深色窗口中，三条预览和同名警告将弹窗增高至 295 pt，底栏仍可操作 | [重名](rename-collision.png) |
| 长正文 | 320 × 355 pt。正文高 414.5 pt，在 180 pt 可视区域内滚动 234.5 pt 至第 24 项。两个长按钮逐行居中，操作位置不变 | [起点](long.png) · [末尾](long-end.png) |
| 长表单 | 320 × 360 pt。第 20 行滚动至可见区域后，继续按钮仍可点击 | [起点](scroll.png) · [末尾](scroll-end.png) |

## 验收方法

- [共用布局](../../../../../ImageGallery/UI/Components/Dialogs/AppDialog.swift)按内容决定短任务高度，长表单独立滚动。操作区保留上下各 12 pt。项目排序与文件夹管理列表可压缩至 140 pt，仍由列表负责滚动。
- [短窗测试](../../../../../ImageGalleryUITests/Dialogs/DialogLayoutUITest.swift)分别检查窗口、弹窗与按钮边界，验证横排和纵排居中。长正文记录滚动前后的真实坐标，长表单检查末行完整进入视口。长按钮使用调试夹具的超长英文标签测试折行。
- [重命名测试](../../../../../ImageGalleryUITests/Dialogs/FormDialogUITest.swift)覆盖非法字符、纠正输入、预览和重名警告。另核对快捷键关闭、智能文件夹创建、导入取消和风险操作的键盘行为。
- 本轮按简体中文范围验收。英文与繁体中文整套界面继续暂缓。项目排序和文件夹管理本轮只核对布局源码，未逐页采集截图。

补充实窗包括[深色网页保存确认](web-page.png)、[删除确认](delete.png)、[新建标签](create-tag.png)和[设置中的插件安装](install.png)。删除确认中按 Return 不执行删除，Escape 取消后素材仍在图库。

Release 严格构建通过。Debug 下 Swift Testing 1308 项（含 1 项 Time Machine 条件跳过）、XCTest 21 项、UI 18 项零失败。对比页六个场景分别检查前、中、后三个滑块状态与截图尺寸。
