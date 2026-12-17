# DS-01.2 · 明度分层与空间色彩深化

2026-12-17 · [主计划](../../../../plans/master-plan.md#ds21) · [规范](../../../../design/design-system.md) · [实窗对照页](compare.html)

采用 **C 组**。浅色画布略暖，深色画布压暗。工具区和设置侧栏在明暗模式下均比画布略亮。导航和操作区用同一底色，作品周围保持连续的留白。

## 同场景比较

在本地打开 compare.html，切换八个场景和两种外观，点击截图查看原图。A、C 各有 16 张，B 只保留有变化的两张设置图。

| 方案 | 浅色设置 | 深色设置 | 比较结论 |
|---|---|---|---|
| A · 433f2502 | [原版](../DS-01.1/surface-settings-light.png) | [原版](../DS-01.1/surface-settings-dark.png) | 设置侧栏比正文暗，和主窗口的层级方向相反 |
| B · 仅统一侧栏 | [浅](B-settings-light.png) | [深](B-settings-dark.png) | 侧栏与工具栏方向一致，浅色正文和导航的分界仍主要靠分隔线 |
| C · 再调整画布 | [浅](C-settings-light.png) | [深](C-settings-dark.png) | 加深正文与导航的明度差，保留原有分隔线、焦点提示及暖棕选中态 |

A 沿用 [DS-01.1](../DS-01.1/README.md) 五组实窗，补拍激活筛选、搜索和摄影作品。B、C 均基于同一版本的正式源码。macOS 27.3 arm64，Debug，简中，主窗口 1470 × 923 pt，设置 820 × 600 pt，2×。使用隔离图库，三张几何测试图和一张 [NASA 阿波罗 11 号发射照片](../../01/README.md)分两批导入。键盘导航开启，系统辅助显示选项采用常规模式。

## 六层取舍

| 层级 | 决定与依据 |
|---|---|
| L0 窗口 | 保留系统窗口底层，避免新增一层不透明填充 |
| L1 画布 | [共享内容色](../../../../../ImageGallery/UI/DesignTokens/Colors/ContentCanvasPalette.swift)由 #F5F5F3 / #242423 调整为 #F2F1EE / #222221。[图库](C-library-light.png)与[查看器](C-viewer-light.png)沿用同一背景 |
| L2 导航与工具区 | [设置侧栏](../../../../../ImageGallery/Scenes/Settings/Views/SettingsSidebar.swift)并入 [chrome](../../../../../ImageGallery/UI/DesignTokens/Colors/ChromePalette.swift) 的 #FBFBFA / #2E2E2D，删除独立色。复核[双面板](C-panels-dark.png)后确认内部填色限于[固定操作区](C-active-dark.png)，保留滚动时的遮挡 |
| L3 控件 | 保留局部状态叠色。常规模式按 [InkPalette](../../../../../ImageGallery/UI/DesignTokens/Colors/InkPalette.swift) 不透明 sRGB 值计算，主文字在两种底色上的最低对比度为 11.81∶1，次文字为 4.78∶1 |
| L4 浮层 | 保留反馈材质和不透明回退。[搜索](C-overlay-light.png)仍使用自身的 12% 黑色遮罩，无需给整个窗口加深 |
| L5 模态 | 保留系统遮罩及投影。[批量重命名](C-dialog-dark.png)正文和底部居中操作区复用 L1、L2 |

## 作品边缘

| 外观 | A 原版 | C 定稿 | 四边绝对明度差，第 10 百分位 / 中位数 |
|---|---|---|---|
| 浅色 | [A](A-artwork-light.png) | [C](C-artwork-light.png) | 53.5 / 156.8 → 50.4 / 153.7 |
| 深色 | [A](A-artwork-dark.png) | [C](C-artwork-dark.png) | 26.0 / 42.3 → 28.6 / 44.9 |

使用 NSBitmapImageRep 读取原始截图，转为 sRGB，按 0.2126 R + 0.7152 G + 0.0722 B 计算 0–255 信号值。以左上为原点，四图作品范围均为 x 1160–2159、y 350–1599 px，逐边比较向内 4 px 与向外 8 px 的绝对差，合计 4500 对。该值用于同图比较，文字对比度单独计算。浅色烟雾处差异略减，深色天空边缘更明显，整体轮廓可辨。保留原图边缘，不增加边框。纯白、高调和近黑满幅作品仍需分别抽验。

## 复跑与范围

[色板测试](../../../../../ImageGalleryTests/UI/ContentCanvasPaletteTests.swift)检查四种外观与增强对比度组合。[窗口测试](../../../../../ImageGalleryUITests/Regression/DesignSurfaceUITest.swift)使用隔离数据。导出仅限窗口附件，排除桌面截图。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination platform=macOS -parallel-testing-enabled NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
  -only-testing:ImageGalleryTests \
  -only-testing:ImageGalleryUITests/LightDesignSurfaceUITest \
  -only-testing:ImageGalleryUITests/DarkDesignSurfaceUITest \
  -only-testing:ImageGalleryUITests/LightArtworkSurfaceUITest \
  -only-testing:ImageGalleryUITests/DarkArtworkSurfaceUITest \
  -only-testing:ImageGalleryUITests/ShortWindowFilterUITest/test_filterFooterStaysVisibleAndClickableWhileScrolling \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_settingsInformationArchitectureKeepsEachTabFocused
```

Debug 测试通过，XCTest 21 项，Swift Testing 1300 项中 Time Machine 属性检查按既有条件跳过 1 项，UI 6 项通过。Release 警告视为错误构建通过。未实测系统增强对比度、减少透明度切换和转场中间帧。状态色及灰阶选择辨识归 DS-01.3。
