# DS-01.3 · 强调与状态色

2026-12-18 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md) · [灰阶与彩色切换](compare.html)

[后续精修与当前实窗](refinement/README.md)记录常规勾号调整、弹窗尺寸与工具栏更新。下文保留首轮验收结果。

从 267eb13c 的[设置](../DS-01.2/C-settings-light.png)与[主图库](../DS-01.2/C-library-dark.png)出发。macOS 27.3 arm64，Debug 正式窗口，隔离图库导入三张几何测试图，简中，键盘导航开启。主窗 1470 × 923 pt，设置 820 × 600 pt，2×。不改变用户系统显示选项。

## 候选与采用

- 保留原有暖棕及设置浅色的淡选中底。原方案主要靠行底色标明选择，浅色设置的选中和悬停在去色后容易混淆。[共享行](../../../../../ImageGallery/UI/Components/Sidebar/SidebarRow.swift)增加勾号，原有辅助功能选中语义保留。焦点竖线在行外，切回点击时消失。
- [失焦选中底](../../../../../ImageGallery/UI/Components/Sidebar/SidebarStyle.swift)比较 62%、55%、50% 三档。深色下按实际主文字及 92% 副文字合成，标题 / 副文字分别为 4.43 / 4.02、4.93 / 4.46、5.34 / 4.81。采用 50%。原测试以纯白代替实际主文字，现直接取产品色板。
- 浅色普通行按下时，原次文字在 chrome 上约 4.30∶1。指针悬停时副标题和计数提升为主文字。拖放数量采用动作墨色，保留暖棕作为导航实底。
- [风险文字](../../../../../ImageGallery/UI/DesignTokens/Colors/InkPalette.swift)与错误提示共用独立前景，增强对比度另设配色。保留系统红色徽标和用户色标。

## 合成对比度

[测试](../../../../../ImageGalleryTests/UI/SidebarStyleTests.swift)逐通道按 sRGB 透明度合成，线性化后计算相对亮度比。每列取画布和 chrome 上默认、悬停、按下、选中、强选中十组的最小值。检查文字 ≥ 4.5∶1，焦点和必要轮廓 ≥ 3∶1。

| 外观 | 链接及动作 | 风险及错误 |
|---|---:|---:|
| 浅色 | 5.40 | 4.65 |
| 深色 | 5.60 | 4.53 |
| 浅色增强 | 4.70 | 5.87 |
| 深色增强 | 4.59 | 5.16 |

## 实窗复验

[配对测试](../../../../../ImageGalleryUITests/Regression/DesignSurfaceUITest.swift)选择图库第一项，打开筛选并按 Esc，进入查看器再返回，打开批量重命名后取消。点击侧栏图片，向下切到视频，向上返回图片。进入设置，点通用并悬停图库，按下、上方向键。检查悬停、焦点及勾号同时存在时的区别。

```sh
xcodebuild test -scheme ImageGallery -project ImageGallery.xcodeproj \
  -destination platform=macOS -parallel-testing-enabled NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
  -only-testing:ImageGalleryTests \
  -only-testing:ImageGalleryUITests/LightDesignSurfaceUITest \
  -only-testing:ImageGalleryUITests/DarkDesignSurfaceUITest
```

首次复测时，主窗向下键仍作用于图库，图片行保持选中。只清除查看器遗留焦点未能解决问题。[窗口按键处理](../../../../../ImageGallery/Scenes/MainWindow/Root/Input/MainWindowGridInputModifiers.swift)现优先调用[焦点侧栏](../../../../../ImageGallery/UI/Components/Sidebar/SidebarKeyboardNavigation.swift)提供的导航操作，文本编辑时忽略，其他情况继续走图库移动逻辑。明暗两组均验证图片项消失后重新出现。

### 灰阶采样

[对照页](compare.html)提供浏览器灰阶模拟，原始截图保持原样。另用 NSBitmapImageRep 读取窗口截图并转为 sRGB，按相对亮度比较标记与相邻底色，排除色相信息。以下为实心部分的峰值对比度，非整行平均值。

| 状态 | 浅色 | 深色 |
|---|---|---|
| [主窗](navigation-light.png)勾号 / [焦点](navigation-dark.png) | 5.80 / 12.63 | 7.13 / 9.88 |
| [设置](focus-light.png)勾号 / [焦点](focus-dark.png) | 14.07 / 12.63 | 7.13 / 9.88 |

截图左上角为原点。主窗视频行中心 y = 556 px，设置图库行 y = 200 px，通用行 y = 128 px。上下各取 14 px，勾号 x = 296–336，行底 x = 260。主窗竖线 x = 6–15，设置竖线 x = 16–21，底色 x = 4。设置[悬停](hover-light.png)时竖线区域无 ≥ 3∶1 的像素，[按键返回](return-light.png)后有 116 个，深色结果相同。未切换系统级灰阶和增强对比度，增强色值采用单元测试验证。此次使用简中标准宽度，长名称及窄栏仍需另验。

### 结果

Release 严格构建通过。XCTest 21 项通过，Swift Testing 1298 项中 Time Machine 属性检查按既有条件跳过 1 项。窗口配对 2 项和图库键盘选择、重命名确认、搜索建议键盘导航 3 项均通过。工程脚本回归 69 项通过。
