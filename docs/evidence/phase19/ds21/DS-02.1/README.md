# DS-02.1 · 字阶映射

2026-12-18 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md) · [逐项测量和引用位置](roles.md)

基于 b8225fa7，macOS 27.3（26C62），简体中文。用正式 Debug 应用和隔离图库采集六张窗口原图。审查覆盖 40 个直接使用的字体角色或函数，共 208 处引用，其中 20 处显式指定字重，含重复指定。保留当前页面字号，移除无调用的 badge，工具栏数量继续使用 toolbarCountBadge。

## 正式界面的阅读顺序

下表单位为 pt，R 为常规，M 为中等，S 为半粗，B 为粗体。字号来自默认环境，截图用于核对层级和布局。候选值见设计规范。

| 场景 | 当前字号与字重 | 判断与后续检查 |
|---|---|---|
| [设置](surface-settings-light.png) | 页标题 18 S，分组 13 S，行标题 13 M，说明 12 R，分段选项 12 R，选中 12 M | 组标题与行标题同号，分组靠留白、颜色和字重建立。语言说明已换行，三语复测时对齐控件与首行，保留第二行空间。 |
| [筛选](surface-panels-light.png) | 标题 15 S，分组 11 S，字段名 10 R，值 12 R，选项 12 M | 值比组名大，适合快速扫读条件。检查长选项换行后能否找到所属组。 |
| [单项详情](design-type-detail.png) | 标题 15 S，字段名与辅助说明均为 10 R，字段值 12 R | 标签与说明在字阶上完全相同。保留值优先，优先验证日期、文件位置折行和字段归属，再比较标签 11 R 的方案。 |
| [批量详情](design-type-batch.png) | 分组 11 S，辅助说明 10 R，属性值 12 R | 批量影响范围需要在操作前读到，检查提示与普通注释同级时的可辨性。 |
| [列表](design-type-list.png) | 文件名继承表格，大小与日期 10 M 等宽数字。网格文件名用 AppKit body 13 R，悬停信息 11 M | 同类元数据存在 10 与 11 两档。列表优先试验 11 pt，复测列宽、日期尾部和窄窗截断。网格悬停文字和测宽代码须同步。 |
| [重命名](surface-dialog-light.png) | 弹窗标题 17 S，模板与预览标签 11 M，提示 10 M，预览 13 M 等宽，底部按钮 13 M | 模板说明比标签小 1 pt，长占位符必须保持可辨。预览需保留扩展名。 |
| [搜索](../DS-01.3/refinement/search-initial.png)、消息与反馈 | 搜索和消息标题 17 S，最近搜索 10 S，通知正文 12 M，操作 12 S，存储错误标题 13 S、说明 10 M | 保留独立浮层与常驻面板两档标题。需执行操作的错误说明优先试读 12 R，避免与时间戳同级。 |
| 导航、按钮与计数 | 主侧栏常规项 12 M，设置项 13 M，选中均为 S。侧栏计数 10 R，工具栏徽标 10 S。面板操作 12 M，表单操作 13 M | 保留紧凑与标准操作的区别。选中和悬停时检查文本宽度变化，按钮风险等级继续由语义颜色表达。 |
| 查看器与文档 | 缩放和索引 13 S 等宽数字，媒体时间 10 M 等宽数字。Markdown 一级至三级 26/17/15 S，四至六级 13 B，代码 13 R 等宽 | 内容标题独立于应用标题。计时跨分钟、小时与索引跨位数时检查跳动。 |

## 容易误读的例外

- 系统 caption 和 caption2 在这台 Mac 上都为 10 pt。项目 caption 与 caption2 又都指定 M，不能靠切换这两个角色拉开层级。headline 实测 13 B，强于同号的设置分组标题。
- largeTitle、formTitle、title3 当前只用于图标。表格星形、圆点、折叠箭头及工具栏图标按几何尺寸记录。两处 1 pt 字体服务于调试辅助标识，排除在可见文字下限之外。
- 工具栏原生标题、搜索输入框、系统空状态和表格继承文字由宿主决定，不套用项目 body 数值。AppKit 网格徽标采用系统小号字体 11 pt，显式指定半粗。
- captionMono 仅固定数字宽度，无法保证路径与混排文字等宽。bodyMono 用于完整等宽预览。设置标题与分段控件按 ScaledMetric 初值测量，实际缩放随环境变化。

## 复测

从仓库根目录运行以下命令。测量需要 macOS 26 及以上和对应 Swift SDK。

~~~sh
python3 scripts/scans/typography-audit.py > /tmp/imagegallery-roles.md
diff -u docs/evidence/phase19/ds21/DS-02.1/roles.md /tmp/imagegallery-roles.md
~~~

[扫描脚本](../../../../../scripts/scans/typography-audit.py)读取 [Typography](../../../../../ImageGallery/UI/DesignTokens/Typography.swift) 及扩展，在临时目录通过 SwiftUI 默认环境解析字号和 Core Text 字体名。字体名不代表每个汉字的回退字体。源码索引按行匹配应用 Swift 文件中的直接引用、NSFont 和局部 system 调用，排除字体定义、DesignGallery 和行注释。索引包含条件分支，无法推断继承样式和运行时显示次数。系统升级或源码换行后请人工复核差异。

[字阶测试](../../../../../ImageGalleryTests/UI/TypographyDynamicTypeTests.swift)检查角色定义、设置输入、选中态和同一环境下的标题、值与标签层级。系统解析字重使用同环境参考字体比较。严格 Release 构建通过，Debug 单测和以下四个 UI 用例通过，Time Machine 属性用例按既有条件跳过。

- LightDesignSurfaceUITest.test_lightSurfaces 提供设置、筛选、重命名。
- ImportTest.test_listContextMenuOpensFromEmptyPartOfPhotoColumn 提供列表。
- ImmersiveViewTest.test_firstZoomStepShowsFeedbackAndInspectorKeepsViewerAvailable 提供单项详情。
- BatchInfoInspectorUITest.test_multipleSelectionOpensAnInWindowBatchInspectorDrawer 提供批量详情。

后续按 DS-02.2 三语基线、DS-02.3 属性与数字、DS-02.4 长文本依次验证。当前截图未覆盖三语和辅助字号组合。
