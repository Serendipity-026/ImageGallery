# DS-02.2 · 简体中文基线

2026-12-18 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md) · [上一轮字阶](../DS-02.1/README.md)

基于 3b71f4e3，macOS 27.3，Debug 正式窗口、隔离图库、默认字号。按本轮调整后的范围验收简体中文。英文和繁体中文暂缓，未修改这两种语言的译文。复测字体表与 DS-02.1 一致。

## 实窗比较

| 场景 | 原窗口 | 本轮窗口 | 采用依据 |
|---|---|---|---|
| 设置 | [两行说明](../DS-02.1/surface-settings-light.png) | [通用设置](settings.png) | 精简语言说明，820 pt 窗口内从两行变为一行。下一行上移 16.5 pt，右侧控件仍与标题居中。长说明保留自然换行。 |
| 筛选 | [原筛选](../DS-02.1/surface-panels-light.png) | [选择行](filter.png) | 原来的固定顶部补偿让空标签、色标和星级出现不同偏差。共用首排高度后，文字与控件视觉中心一致。 |
| 详情 | [原单项详情](../DS-02.1/design-type-detail.png) | [单项详情](detail.png) | 单项和批量的评分改为垂直居中。单项色标、标签与筛选共用选择行，保留文字属性的首行基线。 |
| 重命名 | [输入法标记遮挡提示](../DS-02.1/surface-dialog-light.png) | [输入前](rename.png) · [无效模板](invalid.png) · [多项重名](collision.png) | 将模板说明移到输入框上方。重名提示使用与按钮一致的“应用”，保留自动后缀说明。预览展开后底部操作仍居中。 |

## 测量与回归

[简中实窗测试](../../../../../ImageGalleryUITests/Regression/TypographyBaselineUITest.swift)按辅助功能元素外框测量。每对元素互不重叠，垂直中心差须在 1 pt 内。该指标用于文字与图形控件的视觉对齐，不能直接测量字体内部的字形基线。

| 窗口 | 抽样行 | 文字框高度 | 右列元素高度 | 最大中心差 |
|---|---|---|---|---|
| 筛选 | 标签、色标、最低评分 | 13 pt | 13、24、24 pt | 0 pt |
| 单项详情 | 评分、色标、标签 | 13 pt | 26、24、13 pt | 0 pt |
| 设置 | 语言、外观、所有偏好设置 | 16 pt | 24、28、28 pt | 0 pt |

[设置行测试](../../../../../ImageGalleryTests/UI/TypographyDynamicTypeTests.swift)用 NSHostingView 按 820 和 720 pt 窗口对应的内容宽度测量同一长说明。标准宽度下长文高于短文，窄宽度下长文进一步增高。这里验证组件自适应，未截取 720 pt 整窗。

严格 Release 构建与 Debug 单元测试通过，既有 Time Machine 属性测试跳过。除上述简中实窗用例，还复跑以下四条路径。

- FilterPanelUITest.test_mediaKindsFitOneRowAndSupportMultipleChoices
- BatchInfoInspectorUITest.test_multipleSelectionOpensAnInWindowBatchInspectorDrawer
- FormDialogUITest.test_batchRenameValidatesInputAndCancels
- RenamePreviewUITest.test_renameExpandsForThreePreviewsAndCollisionWarning

重拍时在测试宿主启用拼音输入法，核对初次聚焦时的浮动标记。系统决定标记出现的时机，自动测试只断言模板提示在输入框上方。未做所有输入法及辅助字号组合验收。
