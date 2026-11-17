# Quick Look 空格键快速预览 — 交互方式原生感改造

日期：2026-11-17 · 状态：已实现并验证（编译通过） · 未提交推送

## 目标

对齐 Finder / Apple Photos 的键盘分层：**空格 = Quick Look 快速预览浮层，回车 / 双击 = 完整打开 viewer**。
此前网格与列表两个浏览面都把空格当作「打开 viewer」，与本机原生图库习惯不符。

## 改动

### 新增

- `ImageGallery/Scenes/MainWindow/PhotosStyle/QuickLook/QuickLookController.swift`
  - `QuickLookController`：`QLPreviewPanelDataSource` + `QLPreviewPanelDelegate` 单例，
    `present(fileURLs:at:)` 展示系统 Quick Look 面板，`becomesKeyOnlyIfNeeded = true`
    （点击主窗口即关，对齐 Finder）。
  - `QuickLookItem`：`QLPreviewItem`，用文件名填 `previewItemTitle`。

### 修改

| 文件 | 变更 |
|---|---|
| `NativePhotoGridInteractionPolicies.swift` | `shouldOpen`（Return=36）与 `shouldQuickLook`（Space=49）拆分，`isPlainActivation` 逻辑不变 |
| `NativePhotoCollectionView.swift` | 新增 `onQuickLook` 回调；`keyDown` 中空格 → `onQuickLook`，回车 → `onDoubleClick` |
| `NativePhotosCollectionGrid.swift` | coordinator 安装 `onQuickLook`；`handleQuickLook()` 按选中集有序 IndexPath 收集 `fileURL`，起始项优先 `selectionAnchorID ?? keyboardFocusedID ?? selectedIDs.first` |
| `PhotoListView.swift` | `.onKeyPress(.space)` → `quickLookSelectedPhoto`（Quick Look），`.return` 保持打开 |
| `Animation.swift` | 删除未使用的 `Animations.press` 死 token |
| `NativePhotoGridInteractionPolicyTests.swift` | 新增 `returnOpensViewerWhileSpaceRaisesQuickLook` / `activationBacksOffWhenModifiersAreHeld` |
| `Phase6PresentationPolicyTests.swift` | 删除 `Animations.press == nil` 断言 |
| `HANDOFF.md` §3.16、`docs/reviews/.../02-矩阵` | 同步空格键 / Quick Look 状态 |

## 验证

| 项 | 结果 |
|---|---|
| 契约测试（45 项） | ✅ OK |
| 静态分析 gate | ✅ PASS |
| `build-for-testing` | ✅ SUCCEEDED（0 error；AppIntents 元数据跳过为既有无关 warning） |
| `git diff --check` | ✅ clean |

## 已知限制（需普通终端实测确认）

1. 本机 runner 起不了测试宿主，Quick Look 浮层的**真实视觉**与「再按空格关闭」的
   焦点时序无法在无 GUI 环境确认。
2. 多选预览的起始项优先「最后选中」；若 SwiftUI selection 快照落后一拍，起始项可能
   退化为第一张选中项（功能不受影响，仅起始位置）。
3. 列表视图 Quick Look 仅预览单张选中照片；网格 Quick Look 预览整个多选集。
