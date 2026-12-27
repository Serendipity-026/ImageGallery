# DS-10.2 · 状态矩阵

2026-12-25 · macOS Debug。运行 `bash scripts/design_gallery.sh light` 后打开「状态矩阵」。左右两列共用内存中的选择与输入。左侧可操作，右侧禁用。演示只更新控件状态，应用和取消均不修改文件。

## 语言、宽度与外观

每种语言依次切换以下四组条件。宽度表示展示区的内容宽度，窗口保持 940 pt。常规每列 427 pt，窄版每列 302 pt，列间距 16 pt。表内开启减少动态效果，开关仅模拟展示页内的 SwiftUI 事务。增强对比度与减少透明度同时启用时，反馈区优先采用增强对比度边界。

| 外观与宽度 | 辅助选项 | 简体中文 | 繁體中文 | English |
|---|---|---|---|---|
| 浅色 870 pt | 系统底色策略 | [常规](zh-Hans-light.png) | [常規](zh-Hant-light.png) | [Regular](en-light.png) |
| 浅色 620 pt | 减少透明度 | [窄版](zh-Hans-opaque.png) | [窄版](zh-Hant-opaque.png) | [Compact](en-opaque.png) |
| 深色 620 pt | 减少透明度与增强对比度 | [窄版](zh-Hans-both.png) | [窄版](zh-Hant-both.png) | [Compact](en-both.png) |
| 深色 870 pt | 增强对比度 | [常规](zh-Hans-contrast.png) | [常規](zh-Hant-contrast.png) | [Regular](en-contrast.png) |

开发工具栏、状态列名和底色说明保留简中。日期、标签匹配、外观、评分、操作和反馈取样例语言。分段控件在矩阵中使用 264 pt 宽度，容纳英文长选项。正式设置窗口继续使用原有布局。

## 控件与键盘

| 控件 | 检查动作和可观察结果 |
|---|---|
| 模板输入与应用 | 清空后禁用，输入斜线后显示[错误说明](invalid.png)，替换合法模板后恢复。进入[加载](loading.png)保持按钮尺寸，取消后可重新应用。 |
| 开关和复选框 | 切换文件名和起始日期，检查右列的值同步，右侧仍禁用。 |
| 标签匹配 | 点击全部标签，↑ 切至任一，↓ 返回全部。切换语言和外观后保留选择。 |
| 外观分段 | [悬停](hover.png)保持选项尺寸和选择。点击浅色后按 → 选深色并显示[键盘焦点](keyboard.png)，← 回浅色。这里的选择只影响控件样例。 |
| 评分和标签 | [混合评分与选中标签](initial.png)起步，点第四星后再次点击清除，取消 RAW 后核对右列。检查单星辅助功能名称随语言更新。 |
| 组件页 | Tab 与 Shift-Tab 往返输入框，失焦保留错误，Esc 取消对话框并保留标签。试用进度取消、失败关闭、重试和成功提示自动消失。 |
| 正式窗口 | 单独运行设置分段和开关、日期复选框、标签互斥及多选评分与色标回归。 |

联合回归通过 6 项单元测试与 9 项界面测试。日期筛选曾在点击更多筛选后找不到起始日期。补充等待按钮出现和检查选中状态后，单独连续复测 3 次均通过。加载截图中可见系统输入源浮标。

这是 12 组定向组合。未逐帧采集按下动画，未覆盖系统级 VoiceOver 朗读、所有辅助功能排列或所有窗口宽度。[测试记录](checks.txt)与[自动化入口](../../../../../ImageGalleryUITests/Regression/DesignGalleryUITest.swift)可供复测。

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest \
  -only-testing:ImageGalleryUITests/SelectionControlsUITest \
  -only-testing:ImageGalleryUITests/PhotoColorLabelUITest/testRatingAndColorRespectMultiSelectionAndClear \
  -only-testing:ImageGalleryTests/FeedbackPresentationTests \
  -only-testing:ImageGalleryTests/RatingChoiceTests
```
