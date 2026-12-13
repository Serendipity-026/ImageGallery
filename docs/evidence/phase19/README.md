# Phase 19 首批定向验证

[设计决策](../../design/PHASE19-POLISH-2026-12-13.md) · [三组交互样稿](studies.html) · [复跑命令](../../../TESTING.md)

样稿用于比较排版。下表使用隔离图库的 Xcode 测试附件。窗口大小和内容随用例变化，比较时以控件边线、文字换行和操作可达性为准。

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

以上记录为[十批执行指令](../../design/PHASE19-POLISH-2026-12-13.md)启动基线。已有三组试验和窄窗截图不计入[六组明暗目标样稿](../../design/DESIGN-SYSTEM-2-2026-12-13.md)。从第 1 批 01 主图库起按场景追加记录。状态以[主计划](../../audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)为准。

每条记录包含以下内容。

- 日期、批次、NP、场景编号、系统与应用版本、窗口尺寸、缩放、外观、语言、辅助设置。
- 素材来源与使用权限、样本数量、当前选择、复现步骤、基线与目标图、真实窗口或录屏链接。
- 问题、采用或放弃的方案及理由、实际参数、对比度、受影响组件。
- 执行命令、结果包位置、通过与跳过数量、缺陷与复跑结论、未测范围和下一个未完成步骤。
