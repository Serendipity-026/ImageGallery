# DS-10.1 · 基础样本

2026-12-25 · macOS Debug 独立展示页。运行 `bash scripts/design_gallery.sh light`，选择「基础样本」。切换顶部深色与窄版查看另一个组合。窄版把内容限制在 620 pt，常规为 870 pt。展示页使用简中说明，不接入用户图库或偏好。

| 样本 | 浅色常规 | 深色窄版 | 读法 |
|---|---|---|---|
| 色板 | [浅色](Colors-light.png) | [深色](Colors-dark-compact.png) | 九个角色分别显示生产色与候选色。按外观读取 sRGB 与不透明度，浮层仅展示底色。 |
| 字阶与间距 | [浅色](Type-light.png) | [深色](Type-dark-compact.png) | 对照相同文案的字号和字重。间距色条宽度等于标注值，右侧单列 32 pt 页面留白候选。 |
| 图标、圆角与阴影 | [浅色](Shape-light.png) | [深色](Shape-dark-compact.png) | 使用正式工具栏符号、画布和命中区。圆角对照包括 10 pt 表单与 16 pt 大型模态试验。四组阴影显示半径、偏移与不透明度。 |

## 来源与边界

[基础样本源码](../../../../../ImageGallery/Scenes/DesignGallery/GalleryFoundations.swift)复用[设计参数](../../../../../ImageGallery/UI/DesignTokens)和[工具栏样式](../../../../../ImageGallery/UI/Components/Navigation/ToolbarIconStyle.swift)。候选取自[设计规范](../../../../design/design-system.md)，只在展示页生效。图标与阴影没有独立的改版提案，标明沿用。密度方案仍在[密度对照](../DS-08.2/README.md)中单独比较。

macOS 26 及以上按当前环境解析字号，较早系统使用 [DS-02.1](../DS-02.1/README.md) 与 [DS-02.3](../DS-02.3/README.md) 的默认测量值。字重按角色标注。

[界面测试](../../../../../ImageGalleryUITests/Regression/DesignGalleryUITest.swift)从组件页进入基础样本，逐页核对两列位置、可见范围和配色，再返回组件页。既有测试另查密度、禁用、键盘和反馈。[运行记录](checks.txt)仅对应隔离展示页。正式窗口、辅助功能组合与 Release 检查按后续步骤验收。

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest
```
