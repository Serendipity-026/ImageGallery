# Quick Look 空格键快速预览 — 交互方式原生感改造

日期：2026-11-17 · 状态：已实现并验证（编译通过）；同日补「三层空格统一」 · 未推送远端

> **2026-11-18 已撤销**：用户要求取消「按空格打开预览」。三处空格入口（网格
> `keyDown`、列表 `.onKeyPress`、窗口级 `gridInputHandling`）与
> `QuickLookController` / `QuickLookTogglePolicy` / `QuickLookSelectionResolver`
> 全部删除；空格改为被网格吞掉，避免 AppKit 对无人处理的按键发提示音。本文保留
> 为实现过程的历史记录，不再描述当前行为。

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
| `NativePhotosCollectionGrid.swift` | coordinator 安装 `onQuickLook`；`handleQuickLook()` 用共享 resolver 按显示序收集选中照片，锚点优先 `selectionAnchorID ?? keyboardFocusedID` |
| `PhotoListView.swift` | `.onKeyPress(.space)` → `quickLookSelectedPhoto`（Quick Look），`.return` 保持打开 |
| `Animation.swift` | 删除未使用的 `Animations.press` 死 token |
| `NativePhotoGridInteractionPolicyTests.swift` | 新增 `returnOpensViewerWhileSpaceRaisesQuickLook` / `activationBacksOffWhenModifiersAreHeld` |
| `Phase6PresentationPolicyTests.swift` | 删除 `Animations.press == nil` 断言 |
| `ContentView+MainWindowBodyActions.swift` | 窗口级 `onSpace` 从 `enterImmersiveFromSelection()` 改为 resolver + Quick Look（补漏第三层） |
| `QuickLookSelectionResolver.swift`（新增） | 泛型纯策略：显示序 + 锚点 → 有序 URL + 起始索引 |
| `QuickLookSelectionResolverTests.swift`（新增） | 6 例覆盖顺序 / 锚点 / 回落 / 缺文件不错位 / 空选中 |
| `HANDOFF.md` §3.16–3.17、`docs/reviews/.../02-矩阵` | 同步空格键 / Quick Look 状态 |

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

## 补遗：三层空格统一（同日第二轮）

第一轮只改了 AppKit 网格 `keyDown` 与列表 `.onKeyPress` 两层。窗口级 SwiftUI
surface（`gridInputHandling` 挂在 content body）的 `.onKeyPress(.space)` 仍指向
`onSpace: enterImmersiveFromSelection()` —— 焦点离开 collection view（点过工具栏 /
空白区 / 切换视图）时空格会打开 viewer，与 Quick Look 分层冲突。

修复：新增 `QuickLookSelectionResolver`（泛型 `nonisolated` 纯函数），按显示序筛出
「已选中且文件存在」的项，返回有序 URL 与锚点起始索引；网格 `handleQuickLook` 与
窗口级 `onSpace` 都接入，三层共用同一规则，`onReturn` 仍是打开 viewer。缺失文件的
项被跳过时起始索引不会错位（有单测固定）。

验证追加：release-gate 11 项 PASS；定向单测仍因本机 runner 秒退无法执行
（`test runner exited with code 0 before establishing connection`），需普通终端确认。
