# Phase 19 首批定向验证

[设计决策](../../design/PHASE19-POLISH-2026-12-13.md) · [三组交互样稿](studies.html) · [复跑命令](../../../TESTING.md)

样稿用于比较排版。下表使用隔离图库的 Xcode 测试附件。窗口大小和内容随用例变化，比较时以控件边线、文字换行和操作可达性为准。

## NP-1906 · Design System 2.1 证据约定

[主计划](../../plans/master-plan.md#ds21)维护执行顺序。按子项在本目录的 ds21/ 下归档，示例为 ds21/DS-01.1/README.md。每次归档后在此追加链接。每项写明日期、构建来源、窗口尺寸、素材、语言、外观、辅助功能、复现步骤、候选比较、采用理由、正式源码路径、测试结果和未覆盖项。截图仅包含隔离测试窗口，录屏需覆盖交互起止。盘点项可只附基线。保留原样时附比较依据。

- [DS-01.1 表面盘点](ds21/DS-01.1/README.md)涵盖五组明暗正式窗口、六层映射和 Esc 复测。
- [DS-01.2 明度分层](ds21/DS-01.2/README.md)包含[实窗对照页](ds21/DS-01.2/compare.html)、六层取舍和摄影作品边缘采样。
- [DS-01.3 强调与状态色](ds21/DS-01.3/README.md)包含[灰阶预览](ds21/DS-01.3/compare.html)、失焦对比度和键盘路径。
- [DS-01.4 材质回退](ds21/DS-01.4/README.md)提供[四个场景的明暗及辅助显示对照](ds21/DS-01.4/compare.html)。
- [DS-02.1 字阶映射](ds21/DS-02.1/README.md)提供六张正式窗口截图及[字体与引用索引](ds21/DS-02.1/roles.md)。
- [DS-02.2 简体中文基线](ds21/DS-02.2/README.md)记录设置、筛选、详情与重命名的实窗和对齐测量。
- [DS-02.3 属性与数字](ds21/DS-02.3/README.md)记录混合素材列表、单项与批量详情、时间码和页码的对齐依据。
- [DS-02.4 长文本](ds21/DS-02.4/README.md)记录窄窗文件名、路径展开与复制及说明换行。
- [DS-03.1 横向锚点](ds21/DS-03.1/README.md)提供[主窗口明暗叠图](ds21/DS-03.1/compare.html)与侧栏、画布、详情面板的偏差测量。
- [DS-03.2 纵向节奏](ds21/DS-03.2/README.md)提供[设置与详情叠图](ds21/DS-03.2/compare.html)，对照信息行、分组和恢复区间距。
- [DS-03.3 光学居中](ds21/DS-03.3/README.md)提供[局部放大叠图](ds21/DS-03.3/compare.html)，标注图标、计数与文字中心和工具栏按钮范围。
- [DS-03.4 弹窗比例](ds21/DS-03.4/README.md)提供[短窗实测对比](ds21/DS-03.4/compare.html)，覆盖确认、重命名错误、智能文件夹、快捷键和长内容滚动。
- [DS-04.1 按钮族](ds21/DS-04.1/README.md)记录提交、取消、风险及图标按钮的轮廓、命中范围和加载状态。
- [DS-04.2 选择控件](ds21/DS-04.2/README.md)记录设置开关、标签单选、日期复选及分段焦点，附禁用态和混合值验证。
- [DS-04.3 输入与编辑](ds21/DS-04.3/README.md)记录占位文字、菜单选择、清除与焦点、模板错误及中文组合输入验证。
- [DS-04.4 连续调节](ds21/DS-04.4/README.md)记录缩放、设置、进度及音量的拖动、键盘步进、焦点归属和端点测试。
- [DS-04.5 素材控件](ds21/DS-04.5/README.md)记录评分、色标、标签和只读进度在图库、列表、详情与查看器中的状态和反馈。
- [DS-05.1 符号清册](ds21/DS-05.1/README.md)记录按动作分类的图标、字号和占位，附源码索引、明暗实窗辅助功能快照及待修项。

## NP-1906 · 设计系统 2.0

[全局视觉验收](visual-acceptance/README.md)收录实窗矩阵、动作色修正和验证边界。

[正式页面组件迁移](component-migration/README.md)记录采用项、保留项、实窗截图和复跑范围。

[输入编辑、弹层反馈、展示页实窗截图与复跑方法](design-gallery/README.md)涵盖首批正式组件、隔离样例和待验证项。

## NP-1906 · 第 1 批 05 设置

[明暗对照与交互试用](05/index.html) · [窗口记录与复跑方法](05/README.md)

通用、图库、查看和浏览器已接入正式 SwiftUI。对照页区分改造前、设计样稿、正式实窗及 720 × 480 最小实窗。06 列表与批量整理暂缓。

## NP-1906 · 第 1 批 04 沉浸查看

[背景对照与交互试用](04/index.html) · [真实窗口、候选方案与回归记录](04/README.md)

同一作品对照暖灰和中性灰，比较整窗居中、提示避让、工具栏隐退与返回位置。正式应用仍沿用现有查看器。

## NP-1906 · 第 1 批 03 图库与筛选

[交互试用与对照](03/index.html) · [窗口证据与验证记录](03/README.md)

在同一组六张照片中对照初始状态、组合条件及候选布局。窄窗从一列变为两列的代价是暂时收起导航。

## NP-1906 · 第 1 批 02 图库与详情

[交互试用与对照](02/index.html) · [设计取舍、真实窗口及回归记录](02/README.md)

沿用 01 的六张照片和第二张选中项。真实应用修复窄窗从查看器返回图库时的窗口扩张。图库内直接编辑单张素材仅为评审方案。

## NP-1906 · 第 1 批 01 主图库摄影对照

[交互对照页](01/compare.html) · [八张基线与目标图、素材来源和复跑步骤](01/README.md)

主图库已完成四组明暗宽窄对照，窄窗重启到宽窗时的列宽问题已复现并修正，见[定向复测](visual-acceptance/README.md)。

## 早期主图库布局试验

[打开交互样稿](01/library.html)。用右上角圆形按钮切换明暗，滑杆或加减切换 110、142、175、207、240 五档，点击素材改变选择，左上角按钮切换侧栏。其余工具、导航及评分为排版示意。明暗切换仅用于评审。

| 窗口 | 浅色 | 深色 | 既有窗口参考 |
|---|---|---|---|
| 1440 × 900 | [宽窗浅色](01/01-light-layout.png) | [宽窗深色](01/01-dark-layout.png) | [图库选择](../phase18/after/02-library-selection.png) |
| 690 × 500 | [窄窗浅色](01/01-narrow-light-layout.png) | [窄窗深色](01/01-narrow-dark-layout.png) | [侧栏展开](design-narrow.png) · [侧栏收起](design-narrow-hidden.png) |

- Chrome 无头渲染，比例 1×。打开本地 HTML，使用上述窗口尺寸和查询参数 `?theme=light` 或 `?theme=dark`。24 张由样稿内 SVG 生成的山海插画，默认第 3 档，选中第 2 张。对照截图的素材、窗口大小不同，仅用于比较结构。
- 试用暖棕导航和独立选中描边，避免整块底色改变作品边缘观感。保留常驻评分色标。690 宽初版出现侧栏标题换行，改为 190 宽并收紧图文间距，复查标题与计数同排。窄窗将导入、分享与排序从常驻区域移出，真实窗口仍需验证更多菜单、快捷键和长计数。
- 此轮仅验证布局，后续摄影对照见上方记录。

## 验证边界

网格几何测试使用横竖图、方图和超宽图，覆盖缩略图五档及侧栏压缩后的宽度。窗口用例使用测试素材。真实摄影作品的混排观感、完整键鼠走查、动态效果录屏及全量验收留在后续任务。

## 2026-12-13 · NP-1901–1904

双面板定向运行通过 62 项单元测试和 14 项界面测试。简繁中文五项同排，英文三加二。多选后保留已选条件和清除入口。短窗滚动时底部操作可用。另覆盖长标签、批量选择、混合媒体切换、备注输入、色标和智能项目创建。

|场景|Phase 18|Phase 19 局部截图|
|---|---|---|
|默认筛选|[原面板](../phase18/after/filter-panel-v2.png)|![默认筛选](design-filter-default.png)|
|多项条件|同上|![多项筛选](design-filter-multiple.png)|
|短窗|[原短窗](../phase18/after/design-short-filter.png)|![底部操作](design-short-filter.png)|
|单项详情|[原详情](../phase18/after/04-viewer-inspector.png)|![详情与编辑](04-viewer-inspector.png)|
|批量详情|[原批量详情](../phase18/after/batch-info-inspector-multi-selection.png)|![批量详情](batch-info-inspector-multi-selection.png)|

|英文浅色|繁体中文深色|
|---|---|
|![英文](design-filter-en.png)|![繁体中文](design-filter-zh-Hant.png)|

## NP-1905 · 图库网格

52 项单元测试和 10 项界面测试通过。单元格在常规和紧凑评分间往返时，评分与文件名保持同行基线。窗口回归覆盖多选、框选、方向键、侧栏伸缩、缩放、查看器返回、列表往返和共享转场起点。

![最小档三项选择](design-grid-minimum-selection.png)

[下方窄窗对照](#np-1906)同时用于检查横图与评分行的距离。8 点横距仅在样稿比较，未替换用户偏好。

## NP-1906

首轮侧栏与工具栏回归通过 13 项样式单元测试和 3 项界面测试，部分与上两组重复。侧栏标题直接占用弹性空间，尾部计数优先保留。690 × 500 下“大文件（>5MB）”完整显示。工具栏溢出、侧栏显隐与宽窗搜索通过。待继续核对不同模式下的常用操作位置、分组与长计数。

|状态|Phase 18|Phase 19|
|---|---|---|
|展开|[原窄窗](../phase18/after/design-narrow.png)|![展开](design-narrow.png)|
|收起|[原窄窗](../phase18/after/design-narrow-hidden.png)|![收起](design-narrow-hidden.png)|

~~~sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/SidebarStyleTests \
  -only-testing:ImageGalleryUITests/NarrowLibraryWindowTest \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_wideToolbarSearchOpensAndDismisses
~~~

静态门禁通过，包括差异格式检查、静态分析和 119 项扫描器自测。本轮未运行全量测试及 Release 构建。

## 十批改造的证据归档

以上记录为[十批执行指令](../../design/PHASE19-POLISH-2026-12-13.md)启动基线。已有三组试验和窄窗截图不计入[六组明暗目标样稿](../../design/design-system.md)。从第 1 批 01 主图库起按场景追加记录。状态以[主计划](../../plans/master-plan.md)为准。

每条记录包含以下内容。

- 日期、批次、NP、场景编号、系统与应用版本、窗口尺寸、缩放、外观、语言、辅助设置。
- 素材来源与使用权限、样本数量、当前选择、复现步骤、基线与目标图、真实窗口或录屏链接。
- 问题、采用或放弃的方案及理由、实际参数、对比度、受影响组件。
- 执行命令、结果包位置、通过与跳过数量、缺陷与复跑结论、未测范围和下一个未完成步骤。
