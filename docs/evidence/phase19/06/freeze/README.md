# 整体体验验收与设计冻结

2026-12-27 · NP-1906 · [打开 25 个实窗状态](index.html) · [设计规范](../../../../design/design-system.md) · [测试摘录](checks.txt)

本次冻结覆盖图库、筛选与详情、查看器共用操作和设置层级。页面 06 直接采用生产组件渲染的明暗窗口作为目标，避免维护第二套样式。对照[前一轮列表](../hierarchy/README.md)和[详情减法](../refinement/README.md)，保留表头、48 pt 行距、批量范围提示和逐项色标。撤销后直接显示恢复的行值和混合状态，无需再弹出确认框。

## 列表与批量整理

| 操作 | 浅色 | 深色 | 核对点 |
|---|---|---|---|
| 选择前两项 | [目标](list-light-mixed.png) | [目标](list-dark-mixed.png) | 三星红色、二星蓝色。批量栏显示混合，标题显示选中两项 |
| 统一评分再统一色标 | [应用](list-light-applied.png) | [应用](list-dark-applied.png) | 两项均为三星红色。第三项无评分、无色标 |
| 连续按两次 ⌘Z | [恢复](list-light-restored.png) | [恢复](list-dark-restored.png) | 第一次恢复色标，第二次恢复评分，面板保持打开 |

## 操作与本地化

- [690 × 500 详情](workflow-narrow-details.png)和[1470 × 923 详情](workflow-wide-details.png)使用同一套 60 项样本，首屏分别完整显示 9 和 13 个字段。编辑备注、评分和色标后[窄窗返回](workflow-narrow-returned.png)与[宽窗返回](workflow-wide-returned.png)均保持原选择及位置。
- 筛选在三语明暗六种组合下核对五个类型按钮的可点击性、边界与重叠。英文排成两行，中文一行。批量、单项详情与通用设置分别核对英文浅色、简中浅色和繁中深色，检查范围提示、文件名、关闭按钮与共用说明。
- [英文设置修改前](general-en-before.png)的外观首项截断。改用 [System](general-en.png)，说明跟随 macOS。12 pt 中等字重实测宽 44 pt，每项可用 66 pt。同步精简重启说明，明确诊断与缓存质量分属两个页面。
- 复测缩放与切换、五种格式正反向查看、窄窗搜索与溢出、设置切页、增强对比度选区、减少动态效果下的重试和组件禁用态。

## 复现与范围

macOS 27.3.1、Xcode 27.3、Debug，使用测试隔离目录和合成文件。自项目目录运行下列命令。完整测试名见摘录，可用相同方式逐项复跑。实窗附件取自对应结果包，去除 design- 前缀与自动编号。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/DarkMixedSelectionUITest \
  -only-testing:ImageGalleryUITests/PhotoColorLabelUITest/testMixedSelectionUsesCommonValueAndPreservesUnselectedItem \
  -only-testing:ImageGalleryUITests/LocalizedFilterPanelUITest \
  -only-testing:ImageGalleryUITests/Phase6LocalizationSmokeTest
bash scripts/run-acceptance.sh --static-only
```

NP-1906 保持进行中。下一步按第 2–4 批补验五位计数与嵌套拖放、日期定位和长标签等边界。真实大型图库、VoiceOver 听测、完整输入与动效录屏、发布构建和 NP-1912 全量验收未在本轮覆盖。后续如出现截断、误操作或状态丢失，保留复现样本并更新对应截图和回归测试。

分轮通过 19 项不同的界面用例、1,343 项 Swift Testing 和 21 项 XCTest 单元测试。英文改动后首次 UI 自动化初始化超时，单独重跑英文工作区与设置键盘两项均通过。静态分析、132 项扫描器自测、三语目录和 11 项发布检查通过。
