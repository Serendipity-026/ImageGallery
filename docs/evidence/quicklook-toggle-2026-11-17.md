# Quick Look 空格键接成 toggle — 2026-11-17

日期：2026-11-17 · 状态：已实现并验证（编译通过） · 未推送远端

> **2026-11-18 已撤销**：空格不再打开 Quick Look，`QuickLookTogglePolicy` 连同
> 控制器一并删除。本文仅作历史记录。

## 问题

3.16/3.17 把三处空格入口（AppKit 网格 `keyDown`、SwiftUI 列表 `.onKeyPress`、
窗口级 `gridInputHandling`）都接到了 `QuickLookController.present()`。但 `present()`
在面板已可见时只是 `reloadData` + `makeKeyAndOrderFront`——面板留在前面，不关闭。
由于 `becomesKeyOnlyIfNeeded = true`，面板打开后通常不是 key window，第二次空格事件
仍到主窗口入口，于是走 `toggle` 之前的所有空格都只会"刷新"，没有 Finder 的
"再按空格收起"那半截。`dismissIfVisible()` 定义存在但零调用点。

## 改动

| 文件 | 变更 |
|---|---|
| `QuickLookTogglePolicy.swift`（新增） | 纯策略 `action(isPanelVisible:hasPreviewItems:)` → `present/dismiss/ignore`；关闭优先于打开 |
| `QuickLookController.swift` | 新增 `toggle(fileURLs:at:)` 走策略，`dismissIfVisible()` 真正被调用；`present()` 保留供直接打开 |
| `NativePhotosCollectionGrid.swift` | `handleQuickLook()` 去掉 `guard !empty`，空选中也把空数组交给 toggle（否则关闭路径被 guard 截断） |
| `ContentView+MainWindowBodyActions.swift` | 窗口级 `onSpace` 同上 |
| `PhotoListView.swift` | `quickLookSelectedPhoto` 无选中时也走 toggle，返回 `.handled` |
| `QuickLookTogglePolicyTests.swift`（新增） | 4 例：可见→关（含空选中）、不可见有项→开、不可见无项→忽略、四态穷举 |
| `HANDOFF.md` §3.19、`docs/reviews/.../02-矩阵` | 同步 toggle 状态 |

## 关键决策

- **关闭优先**：面板可见时无论有无可预览项都 dismiss。这样用户在预览期间清空选中，
  仍能用同一个空格键收起面板，不会被 `guard !empty` 卡住。
- **不做 first responder 手动归位**：`becomesKeyOnlyIfNeeded` 下 AppKit 关闭面板会把
  key window / 焦点交还主窗口；手动干预是无法在本机验证的副作用，不引入。
- **策略独立可测**：判定逻辑抽成 `nonisolated` 纯函数，不依赖 AppKit，单测覆盖四态。

## 验证

| 项 | 结果 |
|---|---|
| 契约测试 | ✅ 45 项 OK |
| 静态分析 gate | ✅ PASS |
| release-gate | ✅ 11 项 PASS |
| `build-for-testing` | ✅ SUCCEEDED（AppIntents warning 为既有无关提示） |
| `git diff --check` | ✅ clean |

本机 runner 秒退（`test runner exited with code 0 before establishing connection`），
属已确认的环境限制。真实时序——空格弹出 → 再按空格收起 → 焦点回到网格——需在普通
终端跑 `scripts/run-acceptance.sh` 目视确认。
