# ImageGallery 排障指南

> 更新日期：2026-07-19
> 请先保留用户图库和当前工作树。不要把删除数据、saved state 或未提交修改当成默认排障步骤。

普通用户优先使用界面步骤、保留截图并查看 `~/Library/Logs/ImageGallery/`。本文中的 Xcode、终端、Logger、SwiftData 和源码类型检查面向开发者；如果不熟悉这些工具，不要自行删除容器或终止进程。

## 1. 先收集证据

1. 记录 macOS、Xcode 和 App 构建版本。
2. 记录可重复步骤，并注明所在模式：Library、Viewer 或 Recycle Bin。
3. 保留活动窗口截图；工具栏、对比度和 Glass 外观不要仅根据失焦截图判断。
4. 崩溃时查看 `~/Library/Logs/ImageGallery/`；如果目录尚未生成，保留 macOS 崩溃报告和系统版本交给开发者。
5. 测试失败时保留 `.xcresult`，先读具体断言再复跑。

## 2. 构建与静态门禁

```bash
python3 scripts/run-static-analysis.py
ruby scripts/release-gate.rb
git diff --check

xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  build
```

### Xcode 看到多个 macOS destination

arm64 和 x86_64 可能同时匹配同一台 Mac。这通常是 warning，不是构建失败。最终以 exit code 和 `BUILD SUCCEEDED/FAILED` 为准。

### `Failure collecting logarchive`

Xcode 可能在已通过的测试后报 OSLog archive 收集失败。先检查 test summary；如果断言和 exit code 成功，不把日志归档 warning 误报为产品失败。

## 3. UI 测试无法启动

### `waiting for workers to materialize`

1. 确认没有另一个 xcodebuild/UI runner 正在使用同一 App。
2. 查找明确属于本项目的进程：

   ```bash
   pgrep -fl 'ImageGallery.app|ImageGalleryUITests|debugserver'
   ```

3. `debugserver` 可能属于其他 Xcode 项目。先通过命令行中的 ImageGallery App/DerivedData 路径或父进程确认归属，只终止已确认属于本项目且失去所有者的进程。
4. 用新的 `-derivedDataPath` 和 `-resultBundlePath` 复跑定向用例。

### AX 查询偶发找不到照片

`NativePhotosCollectionGrid` 是 Lazy AppKit grid，只发布可见 cell。需要查询多张照片时：

- 先调到较小缩略图档位，或滚动目标照片到可见区。
- 使用 `photoCell-` identifier 和文件名 label，不依赖子视图序号。
- 上下文菜单未出现时允许重试一次右键操作，点击时从 cell 的 menu 子树取项，避免与主菜单同名命令冲突。

## 4. App 启动与窗口

### 关闭最后窗口后 App 没退出

这是预期的 macOS 行为。从 Dock 或 Window 菜单重新显示单主窗口。

### Settings 和主窗口尺寸互相影响

Settings 应使用独立 `ImageGallery.SettingsWindow` 身份并禁用 restoration。如果复现互相覆盖 frame，先检查 `AppPresentationEnvironment`、`registersSettingsWindowIdentity()` 和 `MainWindowReopenBridge`，不恢复已删除的 `AppDelegate+WindowFrame.swift`。

### App 立即退出

- 先查 crash log 与 Console，不直接删除 SwiftData store。
- 执行 `ruby scripts/release-gate.rb` 确认 sandbox、entitlements 和 Privacy Manifest 配置；该脚本不能代替 crash log 对运行时退出原因的诊断。
- 检查容器中 Application Support 与恢复日志的具体错误。
- 只有当产品代码明确识别为可恢复损坏时，才使用已实现的迁移/恢复策略。

## 5. 导入与文件

### 导入面板没有回到常用位置

安全范围 bookmark 已实现。在 Settings 检查导入位置，重新选择目录以刷新 bookmark。不要把该功能当成未实现项。

### 拖入无反应

1. 确认扩展名在 `ImageImporter.supportedExtensions` 中。
2. 确认 sandbox 能读取来源卷，并检查 `Logger.importer` 错误。
3. 检查 `Photos/` 托管目录、import recovery journal 与 SwiftData save 失败原因。
4. 不要通过清空托管目录来“重试”。

### 照片原片在 Finder 外部丢失

应用会后台检查已管理文件的可用性。先使用显示信息/Finder 命令确认当前 `fileURL`，不手工修改 SwiftData store。

## 6. Viewer

### 双击缩放中心不正确

当前合同是以指针点为中心缩放。如果只在特定缩放比例或 inspector 开启时失败，记录点击坐标、当前 scale/offset 与图片 frame，检查 `ZoomController` 和 `ZoomablePhotoView`。

### 水平滑动不翻页

Viewer 外层页面 DragGesture 必须与图片内部缩放/平移手势同时识别。检查 `PhotoDetailView` 是否仍使用 `simultaneousGesture`，不要用普通 `.gesture` 覆盖子层。

### inspector 覆盖 toolbar

inspector 应作为主内容的 trailing 布局区域，toolbar 仍占据窗口顶部。先检查 `MainWindowPresentationConfiguration` 和 Viewer toolbar mode，不用 overlay 将整个面板盖在窗口上。

## 7. 网格与缩略图

### 侧边栏隐藏/显示后列数变化

目标列数只能在初始布局或用户改变缩略图档位时更新。窗口/侧边栏 resize 只计算当前有效 cell 宽度。检查 `NativePhotoGridColumnPolicy` 与 `SidebarGridResizeTest`，不恢复旧 44pt 常量或临时列数写回。

### 某张照片左下角出现眼睛角标

当前产品不使用“已查看”角标。如果出现，检查 `NativePhotoCellVisualState` 和 `PhotosThumbnailCell`，不把 Viewer 返回定位或键盘焦点状态映射成眼睛图标。

## 8. 性能

当前已有 10k/50k Release 基线，不再使用“5000+ 尚未分析”的旧结论。

- 基线：`docs/audit/PHASE7-PERFORMANCE-BASELINE-2026-07-17.md`
- 预算：`docs/audit/PHASE7-PERFORMANCE-BUDGET.json`
- fixture：`docs/audit/PHASE7-LARGE-LIBRARY-FIXTURE.md`

性能回归必须在 Release、隔离图库和相同环境下采样。不以清空用户缓存、改变图库或单次主观感受作为结论。

## 9. 最后手段

1. Xcode > Product > Clean Build Folder 只清理构建产物。
2. 删除项目专用 DerivedData 前先确认路径，不使用宽泛 wildcard。
3. 重跑定向测试后再跑所属矩阵。
4. 仍无法归因时，保留 `.xcresult`、crash log、Console 日志和操作步骤，在主计划中记录 blocker。
