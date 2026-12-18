# DS-01.3 补充精修 · 侧栏、输入与工具栏

2026-12-18 · [设计规范](../../../../../design/design-system.md) · [首轮记录](../README.md)

基于 13897c54，macOS 27.3 arm64，Debug 正式应用、简中、隔离图库、2× 截图。主窗 1470 × 923 pt，短窗 1470 × 500 pt，设置 820 × 600 pt。使用既有几何图片和阿波罗样片，保留窗口原始附件。键盘导航开启。

| 场景 | 实窗与决定 |
|---|---|
| 主侧栏 | [浅色](navigation-light.png) · [深色](navigation-dark.png)。选中行加粗，键盘上下切换时行外显示 2 pt 竖线。常规外观移除勾号，增强对比度或不依赖颜色区分时保留 |
| 设置侧栏 | 鼠标点击后悬停另一行 [浅色](hover-light.png) · [深色](hover-dark.png)。方向键返回 [浅色](return-light.png) · [深色](return-dark.png)。沿用首轮竖线采样范围，鼠标状态两种外观均无达到 3∶1 的像素，键盘状态各有 116 个。主侧栏键盘状态同样各有 116 个 |
| 批量重命名 | [原固定高度](../dialog-light.png) → [空模板](dialog-light.png) → [单项预览](rename.png)。沿用 440 pt 宽度和居中操作组。[非法模板](rename-invalid.png)和[三项重名](rename-collision.png)按需增高 |
| 搜索 | [初始状态](search-initial.png)中放大镜和原生编辑区独立布局。[无匹配](search.png)时输入框右端清除词语，[混合条件](overlay-light.png)在条件行清除。最近搜索菜单保留清空历史操作 |
| 筛选与徽标 | [浅色](active-light.png) · [深色](active-dark.png)同时显示消息和筛选数字。两者共享暖棕白字徽标，0 隐藏数字，超过 99 显示 99+。保存智能项目移至条件行右侧。[短窗](short-filter.png)下单项条件能完整容纳，改用[混合类型和展开选项](filter-expanded.png)验证滚动后仍可点按保存 |

## 复测

在仓库根执行下列测试。首次短窗用例中内容未溢出，滚动距离为零。补充混合类型后保留实际位移断言，通过短窗复测。合计 16 项不同 UI 用例通过。XCTest 21 项通过，Swift Testing 1298 项含既有 Time Machine 检查跳过 1 项。Release 严格构建通过。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination platform=macOS \
  -parallel-testing-enabled NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
  -only-testing:ImageGalleryTests \
  -only-testing:ImageGalleryUITests/LightDesignSurfaceUITest \
  -only-testing:ImageGalleryUITests/DarkDesignSurfaceUITest \
  -only-testing:ImageGalleryUITests/LightArtworkSurfaceUITest \
  -only-testing:ImageGalleryUITests/DarkArtworkSurfaceUITest \
  -only-testing:ImageGalleryUITests/FormDialogUITest \
  -only-testing:ImageGalleryUITests/RenamePreviewUITest \
  -only-testing:ImageGalleryUITests/ShortWindowFilterUITest \
  -only-testing:ImageGalleryUITests/SearchTest \
  -only-testing:ImageGalleryUITests/SearchSuggestionTest \
  -only-testing:ImageGalleryUITests/ImportTest/test_importMessageCanBeOpenedAndCleared \
  -only-testing:ImageGalleryUITests/ImportTest/test_photoRenameDialogSupportsKeyboardConfirmation
```

本轮未实测系统增强对比度、不依赖颜色区分、99+ 数字和其他语言。未修改系统设置。
