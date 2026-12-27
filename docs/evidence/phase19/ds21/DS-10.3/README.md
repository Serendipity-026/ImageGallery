# DS-10.3 · 实窗对照

2026-12-25 · [打开交互对照页](compare.html) · [运行记录](checks.txt) · [状态矩阵](../DS-10.2/README.md) · [基础样本](../DS-10.1/README.md)

在本地浏览器打开对照页，选择项目后可并排查看两张正式窗口截图，或切换到「样本与实窗」查看展示样本和右图。点击原图可放大检查。页面依赖相邻阶段的原始文件，移动时保留目录结构。

## 阅读范围

- **操作**表示同一流程中的两个状态。本轮在隔离图库中重新采集 17 张正式窗口截图，覆盖查看器、网格、列表、设置、筛选和批量改名。其余操作使用 DS-09 归档。
- **版本**按各阶段记录对照调整前后。列表字阶采用 DS-02.1 与 DS-02.3 的原图，另见[五行大小列对齐前](../DS-02.3/list-before.png)和[对齐后](../DS-02.3/list.png)。具体测量见[字阶与数字](../DS-02.3/README.md)、[横向锚点](../DS-03.1/README.md)、[纵向节奏](../DS-03.2/README.md)、[光学对齐](../DS-03.3/README.md)和[弹窗](../DS-03.4/README.md)。
- **环境**表示语言、外观或辅助功能变化。**实验**仅比较密度方案，采用结论见[密度取舍](../DS-08.3/README.md)。这些组合不能用于计算版本改善幅度。
- 展示样本来自 DS-10.1、DS-10.2 及其同次测试导出的组件页，密度样本沿用 DS-07。样本使用固定数据，实窗采用测试素材。首行展示页为四星红色，实窗为三星蓝色。只比较选中标记、操作和回显。

## 操作对照 · 12 项

| 项目 | 展示页 | 实窗左图 | 实窗右图 | 核对内容与限制 |
|---|---|---|---|---|
| [评分与色标](compare.html#rating) | [样本](gallery-dark.png) | [未评分](asset-inspector-before.png) | [三星与蓝色](asset-inspector.png) | 查看右侧详情。第三颗星和蓝色均可再次点击清除，重新选中后返回网格与列表仍保留。 |
| [外观分段](compare.html#segment) | [样本](../DS-10.2/keyboard.png) | [鼠标选浅色](selection-pointer.png) | [方向键选深色](selection-keyboard.png) | 比较通用设置的焦点环与选项位置。分段外框保持原位，外观随选择改变。 |
| [文件名开关](compare.html#switch) | [样本](../DS-10.2/initial.png) | [切换前](selection-switch-before.png) | [切换后](selection-switch.png) | 设置的查看页切换显示文件名。开关尺寸不变，截图后再次点击还原。 |
| [日期复选框](compare.html#date) | [样本](../DS-10.2/zh-Hans-light.png) | [均未勾选](selection-dates-before.png) | [同时勾选](selection-dates.png) | 更多筛选中两个日期选择器独立展开。随后取消起始日期，结束日期仍保留。 |
| [标签胶囊](compare.html#tags) | [样本](gallery-dark.png) | [未选](selection-tags-before.png) | [选中 Blue](selection-tags-after.png) | 比较筛选面板的 Blue 标签，图标改变，按钮尺寸不变。 |
| [标签匹配](compare.html#radio) | [样本](../DS-10.2/keyboard.png) | [任一标签](selection-radio-before.png) | [全部标签](selection-radio.png) | 已选两个标签。点击切换互斥项，随后按上方向键回到任一标签。 |
| [输入与校验](compare.html#invalid) | [样本](../DS-10.2/invalid.png) | [空模板](rename-empty.png) | [输入斜线](rename-invalid.png) | 批量改名输入框下方出现原因，应用按钮保持禁用，弹窗增高。 |
| [禁用与恢复](compare.html#apply) | [样本](gallery-disabled.png) | [非法模板](rename-invalid.png) | [预览可用](rename.png) | 修正后显示文件名预览并启用应用。展示页为整组禁用，实窗按模板有效性控制单个按钮，按 Esc 退出。 |
| [空状态与引导](compare.html#empty) | [样本](gallery-light.png) | [搜索无结果](../DS-09.2/guidance-search.png) | [清除搜索](../DS-09.2/guidance-restored.png) | 图库恢复原素材与侧栏范围。展示页为空消息，两个场景只比较引导层次。 |
| [失败与加载](compare.html#retry) | [样本](gallery-progress.png) | [播放失败](../DS-09.3/error.png) | [重试加载](../DS-09.3/loading.png) | 实窗注入播放错误，重试后播放禁用。展示页模拟 62% 确定进度，实窗为不确定时长。 |
| [恢复反馈](compare.html#recovery) | [样本](gallery-recovered.png) | [加载中](../DS-09.3/loading.png) | [播放就绪](../DS-09.3/ready.png) | 检查播放入口恢复且仍暂停。展示页使用成功提示，未触发真实备份恢复。 |
| [网格与列表回显](compare.html#grid) | [样本](gallery-dark.png) | [返回网格](asset-grid.png) | [切到列表](asset-list.png) | 检查同一素材的三星与蓝色色标。展示页为四星与红色，比较选中表达和回显机制。 |

## 环境对照 · 6 项

| 项目 | 展示页 | 实窗左图 | 实窗右图 | 核对内容与限制 |
|---|---|---|---|---|
| [色板与画布](compare.html#palette) | [样本](../DS-10.1/Colors-light.png) | [浅色](../DS-01.1/surface-library-light.png) | [深色](../DS-01.1/surface-library-dark.png) | 检查画布、导航和工具栏分层。两张均为早期基线，候选色仅在展示页可见。 |
| [阴影与材质](compare.html#shadow) | [样本](../DS-10.1/Shape-dark-compact.png) | [常规材质](../DS-01.4/dark-material-search.png) | [减少透明度](../DS-01.4/dark-opaque-search.png) | 查看搜索浮层的边界与投影，未覆盖拖拽预览及抽屉的全部阴影。 |
| [增强对比度](compare.html#contrast) | [样本](../DS-10.2/zh-Hans-both.png) | [常规材质](../DS-01.4/dark-material-messages.png) | [增强边界](../DS-01.4/dark-contrast-messages.png) | 对照消息容器底色与边界。系统管理的外部投影不在容器截图内。 |
| [英文长文案](compare.html#english) | [样本](../DS-10.2/en-both.png) | [简中确认](../DS-09.4/confirmation-zh-Hans.png) | [英文确认](../DS-09.4/confirmation-en.png) | 同为两项素材和 30 天期限。比较标题、按钮和正文换行。矩阵应用按钮与正式删除按钮的用途不同。 |
| [繁中引导](compare.html#traditional) | [样本](../DS-10.2/zh-Hant-light.png) | [简中空图库](../DS-09.4/empty-zh-Hans.png) | [繁中空图库](../DS-09.4/empty-zh-Hant.png) | 核对菜单、导入入口和快捷键。开发说明仍为简中，实窗为独立语言启动。 |
| [减少动态效果](compare.html#motion) | [样本](../DS-10.2/zh-Hans-contrast.png) | [默认反馈](../DS-07/design-async-normal-dialog.png) | [减少动态效果](../DS-07/design-async-reduced-dialog.png) | 两组录制参数下归档的落定截图内容相同。仅核对静态布局，动画路径另查 DS-07 的测试记录。 |

## 版本对照 · 9 项

| 项目 | 展示页 | 实窗左图 | 实窗右图 | 核对内容与限制 |
|---|---|---|---|---|
| [列表字阶](compare.html#type) | [样本](../DS-10.1/Type-light.png) | [原列表](../DS-02.1/design-type-list.png) | [调整后](../DS-02.3/list.png) | 观察日期和大小列从 10 pt 中等变为 11 pt 常规。素材组合不同，不比较行数。 |
| [详情间距](compare.html#spacing) | [样本](../DS-10.1/Type-dark-compact.png) | [调整前](../DS-03.2/detail-before.png) | [调整后](../DS-03.2/detail-light.png) | 单项详情带分隔线的组间距从 16 + 1 + 16 pt 收到 24 pt，组内仍为 8 pt。 |
| [双面板与对齐](compare.html#panels) | [样本](gallery-light.png) | [调整前](../DS-03.1/panel-before.png) | [调整后](../DS-03.1/panel-light.png) | 检查侧栏、网格和批量详情的水平锚点。展示页把详情和筛选并列，正式窗口按任务显示。 |
| [导航行与徽标](compare.html#nav) | [样本](gallery-light.png) | [调整前](../DS-03.3/active-before.png) | [调整后](../DS-03.3/active-light.png) | 检查全部素材行的图文中心与右上角徽标。侧栏行高保持 28 pt。 |
| [工具栏图标](compare.html#icons) | [样本](../DS-10.1/Shape-light.png) | [调整前](../DS-03.3/active-before.png) | [调整后](../DS-03.3/active-light.png) | 检查筛选按钮与消息按钮对齐。32 pt 命中区由原实点测试验证，截图仅展示可见符号。 |
| [悬停与移出](compare.html#hover) | [样本](../DS-10.2/hover.png) | [调整前录像](../DS-07/feedback-before.mp4) | [调整后录像](../DS-07/feedback-after.mp4) | 两段无声实录。按住筛选按钮移出，观察底色和图标偏移何时复位。矩阵悬停样本使用分段控件。 |
| [圆角与弹窗](compare.html#radius) | [样本](../DS-10.1/Shape-light.png) | [调整前](../DS-03.4/web-image-before.png) | [调整后](../DS-03.4/web-image.png) | 对照导入确认按钮轮廓和居中布局。16 pt 大型模态圆角仍是候选，未在正式窗口采用。 |
| [表单与操作组](compare.html#dialog) | [样本](gallery-dialog.png) | [调整前](../DS-03.4/smart-before.png) | [调整后](../DS-03.4/smart.png) | 智能项目表单高度从 420 pt 收到 400 pt。展示页为重置确认，核对共用布局与操作分级。 |
| [风险操作](compare.html#risk) | [样本](gallery-dialog.png) | [原确认](../DS-04.1/delete.png) | [明确操作范围](../DS-09.3/delete.png) | 核对移到最近删除的按钮名称、保留期限与取消路径。展示页重置确认不执行真实删除。 |

## 实验对照 · 1 项

| 项目 | 展示页 | 实窗左图 | 实窗右图 | 核对内容与限制 |
|---|---|---|---|---|
| [详情密度](compare.html#density) | [样本](../DS-07/density-dark-compact.png) | [紧凑](../DS-08.2/narrow-compact-details.png) | [标准](../DS-08.2/narrow-standard-details.png) | 同一窄窗比较字段和首屏容量。正式保留标准档，紧凑和宽松仅用于实验。 |

## 未覆盖与复测

展示页的成功提示、加载进度与正式播放重试属于不同业务。未运行真实备份恢复或向外部网站提交请求。未逐项复拍历史版本，未验证全部图标、阴影、语言与屏幕倍率排列。按下与移出见 [DS-07 录屏说明](../DS-07/README.md)，静态图无法给出帧率或动画时长。候选参数、增强对比度和减少透明度的采用范围分别参考[设计规范](../../../../design/design-system.md)和[材质回退](../DS-01.4/README.md)。

[选择控件](../../../../../ImageGalleryUITests/Regression/SelectionControlsUITest.swift)和[评分色标](../../../../../ImageGalleryUITests/Inspector/PhotoColorLabelUITest.swift)已补充操作前截图。改名沿用[弹窗回归](../../../../../ImageGalleryUITests/Dialogs/FormDialogUITest.swift)。仅导出对应测试的窗口附件，文件名去掉 design- 前缀和测试系统附加的编号。

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/SelectionControlsUITest \
  -only-testing:ImageGalleryUITests/PhotoColorLabelUITest/testViewerRatingAndColorRoundTripToGrid \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_batchRenameValidatesInputAndCancels
```
