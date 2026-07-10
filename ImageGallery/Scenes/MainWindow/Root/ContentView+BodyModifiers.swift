//
//  ContentView+BodyModifiers.swift
//  ImageGallery
//
//  V6.128 (UI refactor): 从 ContentView+Lifecycle.swift 抽 contentBodyModifiers + 7 个 helper
//    抽到独立 file, 跟 V6.115 R-15a / V6.117 R-7 / V6.118 R-8 / V6.100.0 P1-a 范式一致
//    (extension 拆 file — Swift 跨 file extension 共享 private 成员)
//
//  抽的 8 个 extension 成员 (按调用链):
//    - appLifecycleHooks (onAppear + 2 .onChange 打包)
//    - notificationHandlers (14 .onReceive + 1 .onChange, 3 Group 分组)
//    - modelStateSync (4 .onChange cache 推送)
//    - contentBodyModifiers (主入口, 26 chained modifier)
//    - onAppearTask (启动 .task 拆 5 步: modelContext / grid cache / warmup / XCUITest)
//    - uitestAutoImportIfNeeded (XCUITest launch arg auto-import)
//    - warmupRecentThumbnails (拉最近 50 张触发 ImageLoader.warmupThumbnails)
//
//  收益: ContentView+Lifecycle.swift 670 → ~420 行 (-250, -37%)
//  范围: 纯 file 迁移, 0 业务逻辑改动
//  验证: 8/8 release-gate + 0 bug-scan + swiftc-parse EXIT=0
//
//  V6.130 (UI refactor): contentBodyModifiers 30 callback 闭包参数 → 1 actions: BodyActions 参数
//  V6.151 (UI refactor): 修 V6.130 抽 BodyActions struct 后 4 call site 漏改 callback 引用 (27 行)
//    gridInputHandling (11) + KeyboardShortcutsConfig (7) + batchActionDialogs (6) + notificationHandlers (3) = 27
//    全部 bare onX/onConfirmX/onX 引用 → actions.X
//    跟 V6.150 ContentView+Sheets.swift 修 2 symbol 漏带 + V6.150 RatingStarsView 修缺 import + 显式 type 同 pattern
//    0 业务逻辑改动
//    BodyActions struct 集中 30 callback, 在 ContentView+BodyActions.swift 独立 file
//    BodyActions struct 集中 30 callback, 在 ContentView+BodyActions.swift 独立 file
//    signature 30 参 → 1 参, body 内部 30 onX → 30 actions.onX
//  0 业务逻辑改动
//
//  V6.96.35.3 (阶段 3 视图与窗口重构 P0-4, sidebar selection 启动恢复): 接通 onRestoreSelection return 值到 model.sidebarSelection
//   之前 V5.59-2 / V6.118: serializeSelection / restoreSelection plumbing 都建好
//     - UserDefaultsKeys.sidebarSelection 已定义 (audit C22 集中常量)
//     - Settings.swift L137 sidebarSelection: String didSet 写 UserDefaults 已建
//     - Settings.init() L301 读 UserDefaults 恢复 String 已建
//     - ContentViewModel+Selection.swift serializeSelection + restoreSelection (9 case + 3 prefix) 已建
//     - BodyActions.swift L64 onRestoreSelection + L65 onSerializeSidebarSelection 已建
//     - ContentView.swift L267 wire: onRestoreSelection: { model.restoreSelection(model.settings.sidebarSelection) } + onSerializeSidebarSelection: { model.serializeSelection($0) } 已建
//   bug: L232 actions.onRestoreSelection() — 调了但 return 值吞了!
//     - callback 算出来 SidebarSelection? 但没赋给 model.sidebarSelection
//     - 实际: ContentViewModel.sidebarSelection 永远 default nil → 启动 sidebar 永远 .all
//     - 0 视觉/0 crash, 但 UserSettings 存的 string 永远 0 读, 持久化机制 dead
//   改: L232 改成 if let restored = actions.onRestoreSelection() { 走 V6.96.17 goBack/goForward 同 isNavigating flag pattern }
//     - onChange 见 isNavigating=true 不推 backStack (避免启动时 backStack 多 1 个 nil)
//     - serialize + clearSelection 仍 fire, 但幂等 (写回 UserDefaults 同 key + selection 空 0 删)
//   视觉: 启动 sidebar 恢复上次 selection
//     - "all" 恢复 .all
//     - "folder:UUID" 恢复 .folder(UUID) (V6.08 兼容, UUID 不存在 → nil → 切回 .all)
//     - "tag:UUID" / "smartFolder:UUID" 同样 UUID 模式
//     - "unfiled" / "duplicates" / "recent7Days" / "largeFiles" / "recentlyDeleted" 恢复对应 case
//   0 业务代码改动 (model 0 改, Settings 0 改, plumbing 全建好只缺 1 line 接通)
//   0 风险 (V6.96.17 goBack/goForward 同 pattern 验证过; isNavigating flag 已 work)
//   验证: 启动前切到 "智能文件夹 > 我的 smart folder" (sidebarSelection = .smartFolder(UUID))
//         重启 app → 启动 sidebarSelection 恢复 .smartFolder(UUID) → 切到该 smart folder
//         Photos 真版: 关闭再开还在上次 sidebar 位置
//

import SwiftUI
import SwiftData
import os  // V6.95.53 (V-8 P1): Logger.app for AppleScript 通知 log
// MARK: - V5.59-2: contentBodyModifiers 打包剩余 body modifiers 解决 type-check 超时
//
// 把 .appLifecycleHooks + .gridInputHandling + .contentKeyboardShortcuts +
// .batchActionDialogs + .applySettingsChrome + .exposeUndoManager + 4 个 .onChange + .task
// 全部打包成一个 modifier, 让 ContentView.body 主体只剩 2 个 chained call.
//
// 40+ 参数的 modifier 是 type-check 解决的代价 (V5.59-2 改 showDetail 为 computed proxy 后
// body 推断时间超 60s, 拆出后才 5s 内过编译).
//


