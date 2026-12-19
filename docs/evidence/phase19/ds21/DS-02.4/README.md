# DS-02.4 · 长文本

2026-12-19 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md) · [测试说明](../../../../../TESTING.md)

基于 f82a024d，macOS 27.3，简体中文，默认字号。使用隔离图库中的测试图片，文件名包含中文、下划线、多处句点及 PNG 扩展名。归档仅含目标窗口。

## 实窗与取舍

| 场景 | 处理与验证 |
|---|---|
| [760 × 700 查看器](collapsed.png) | 标题单行、文件名按钮两行，均保留开头与 .png 后缀。文件名悬停提示保留重命名用途及原名。路径预览两行，路径名称与原始文件名分开处理。 |
| [展开路径](expanded.png) | 初版的收起入口随路径末尾移出窗口。最终把操作行放在文本上方，展开后仍可直接收起或复制。超过可见高度的内容通过详情面板滚动阅读。 |
| [设置中的图库位置](settings.png) | 数据文件夹有真实路径，可展开和复制。默认导入位置未设置时只显示状态，避免复制占位文字。设置说明自然换行，控件仍与标题对齐。 |

## 回归

- [LongTextUITest](../../../../../ImageGalleryUITests/Regression/LongTextUITest.swift)检查长文件名、完整路径、展开和收起高度、操作位置以及设置中的空状态。显示效果由窗口原图核对，辅助功能返回的是原始文本。
- [FilePathReadoutTests](../../../../../ImageGalleryTests/UI/FilePathReadoutTests.swift)调用[路径组件](../../../../../ImageGallery/UI/Components/FilePathReadout.swift)的复制方法，将含空格、中文、多层目录和多处句点的 HEIC 路径写入独立剪贴板并逐字比对。实窗仅检查复制按钮可点击，未改动系统通用剪贴板。
- [TypographyDynamicTypeTests](../../../../../ImageGalleryTests/UI/TypographyDynamicTypeTests.swift)在 720、820 pt 设置窗口对应的行宽下比较长说明高度。720 pt 为组件测量。设置原图为默认窗口。
- 网格与列表保留现有中间截断和悬停全文。补充音频标题的中间截断、重命名预览与重复项名称的完整提示。通知保留两行上限，悬停可读全文。此轮未逐一采集这些场景的极长名称截图。

严格 Release 构建、Debug 单元测试及 6 项 UI 测试通过。既有 Time Machine 属性用例按条件跳过。
