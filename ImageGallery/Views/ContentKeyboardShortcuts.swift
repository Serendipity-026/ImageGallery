//
//  ContentKeyboardShortcuts.swift
//  ImageGallery
//
//  ContentView 的全局键盘快捷键集合。
//  V3.5.17：从 ContentView.swift 拆出。
//
//  设计：用 `.background { ... }` 挂载隐藏的 Button + keyboardShortcut，
//  真正的 UI 是 macOS 标准快捷键，Button 只是 SwiftUI 触发键位的机制。
//

import SwiftUI

/// V6.95.24 (V-6 P1 T10): 抽 KeyboardShortcutsConfig struct 持 8 个闭包
///   之前 contentKeyboardShortcuts 函数 11 闭包, 长签名难读
///   调用点 ContentView 实际只传 7 个 (onFocusSearch 也用但调用点未传, fallback)
///   3 个死参数 (onUndo/onRedo/onToggleFavorite) 注释说'调用点不破坏'但调用点从未传
///   T10 一并清掉, 函数签名 11 闭包 → 1 struct 参数
///
/// 字段说明:
///   - 7 个 `() -> Void`: 真正绑 Button 触发
///   - 1 个 `(Int) -> Void`: onSetRating, 评分快捷键 (⌘0-⌘5) 通过 RatingShortcuts.routes 路由
///   - 全部字段默认空实现 `{}`, 调用点不传也不会破坏——避免扩散影响
struct KeyboardShortcutsConfig {
    /// ⌘O 导入
    var onImport: () -> Void = {}
    /// ⌘N 新建文件夹
    var onNewFolder: () -> Void = {}
    /// ⌘R 重置筛选
    var onResetFilters: () -> Void = {}
    /// ⌘C 复制到剪贴板
    var onCopy: () -> Void = {}
    /// ⌘⇧S 切换排序方向
    var onToggleSortDirection: () -> Void = {}
    /// ⌘\\ 切换侧栏显隐 (V6.58 audit P1.7 改键位, 避开 ⌘⇧S 冲突)
    var onToggleSidebar: () -> Void = {}
    // P3-6 (dead field cleanup): 删 onFocusSearch 字段
    //   V4.15.0 删 .focusSearchField 通知, onFocusSearch 变空
    //   V6.95.28 (T10 follow-up) 删 ⌘F hidden button, SwiftUI .searchable 系统接管
    //   字段保留是 T10 设计保留 (struct API 不破坏), P3-6 实施清理
    //   删: var onFocusSearch: () -> Void = {}
    //   验证: 0 reader (字段本身 + 注释, 无代码引用)
    //         0 writer (ContentView.swift:158/168/169 注释确认"不传")
    /// ⌘0-⌘5 评分快捷键 (通过 RatingShortcuts.routes 路由)
    var onSetRating: (Int) -> Void = { _ in }
}

extension View {
    /// ContentView 的全局快捷键：
    /// - ⌘O: 导入
    /// - ⌘N: 新建文件夹
    /// - ⌘R: 重置筛选
    /// - ⌘F: 聚焦搜索框
    /// - ⌘C: 复制到剪贴板
    /// - ⌘⇧S: 切换排序方向
    /// - ⌘⌃S: 切换侧栏显隐（macOS 标准）
    /// - ⌘Z / ⌘⇧Z: 撤销 / 重做（V4.7.0 起由 Edit menu 接管——见 ImageGalleryApp.UndoRedoMenuButtons）
    /// - V5.12: ⌘0 清除评分 + ⌘1-⌘5 设为 N 星（仿 macOS Photos 标准）
    /// - V5.15: 删 ⌘1-6 sidebar smart folder 快捷键——⌘1-5 与 rating 评分快捷键冲突
    ///        仿 macOS Photos 把 ⌘1-5 让给 rating（侧栏 mouse 交互 + ⌘⌃S 切显隐足够）
    ///        砍 onToggleFavorite 参数——工具栏 ❤ 已移除
    /// - V5.52-8: 删 sidebarSelection 参数——之前是 dead arg (// _ = sidebarSelection)
    /// V6.95.24 (V-6 P1 T10): 11 闭包 → 1 config struct
    ///   之前 11 闭包 (含 3 个死参数) 长签名难读
    ///   改 1 KeyboardShortcutsConfig 参数, 字段默认空实现, 调用点不传不破坏
    ///   3 个死参数 (onUndo/onRedo/onToggleFavorite) 完全删——调用点从未传它们
    ///   V5.13 RatingShortcuts.routes 路由表保留 (内部用, T10 报告明确说'保留')
    func contentKeyboardShortcuts(config: KeyboardShortcutsConfig) -> some View {
        // V5.13：抽到 RatingShortcuts.routes 路由表，便于测试
        //   用 local @ViewBuilder function 避免 Group 内混合 Button + ForEach 触发类型推断失败
        @ViewBuilder
        func makeRatingButtons() -> some View {
            ForEach(RatingShortcuts.routes, id: \.rating) { route in
                Button("") { config.onSetRating(route.rating) }
                    .keyboardShortcut(route.key, modifiers: route.modifiers)
                    .hidden()
            }
        }

        return background {
            Group {
                Button("") { config.onImport() }
                    .keyboardShortcut("o", modifiers: .command)
                    .hidden()
                // V5.15：删 ⌘1-6 sidebar smart folder 快捷键——⌘1-5 与 rating 评分快捷键冲突
                //   仿 macOS Photos 把 ⌘1-5 让给 rating
                //   sidebar 仍可 ⌘⌃S 切显隐 + 鼠标点击
                // V5.52-8: 删 sidebarSelection dead arg (原 // _ = sidebarSelection 防破坏)

                Button("") { config.onNewFolder() }
                    .keyboardShortcut("n", modifiers: .command)
                    .hidden()
                Button("") { config.onResetFilters() }
                    .keyboardShortcut("r", modifiers: .command)
                    .hidden()
                // V6.95.28 (T10 follow-up): 删 ⌘F hidden button — SwiftUI .searchable 系统接管
                //   V3.6.23 加此 button 调 onFocusSearch() 聚焦搜索框
                //   V4.15.0 删了 .focusSearchField 通知, onFocusSearch 变空
                //   V4.8.1 起 MainSplitView 用 .searchable(text:) — SwiftUI macOS 14+ 系统级
                //     自动响应 ⌘F (Edit > Find > Find…), focus NSSearchField
                //   自定 button 抢了 ⌘F (V6.58 教训: hidden button modifier-disambiguation
                //     last-registered wins), callback 空 → ⌘F 按下什么也不发生
                //   修法: 删 button, SwiftUI .searchable 系统级接管
                //   跟 V6.58 改键位避开冲突范式一致 (T10 audit 提到的 .searchable 已接管)
                //   KeyboardShortcutsConfig.onFocusSearch 字段保留 (T10 设计不变)
                Button("") { config.onCopy() }
                    .keyboardShortcut("c", modifiers: .command)
                    .hidden()
                Button("") { config.onToggleSortDirection() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                    .hidden()
                // V3.5.12：⌘⌃+S 切换侧栏显隐（macOS 标准）
                // V6.58 (audit P1.7): 改用 ⌘\ 避开 ⌘⇧S (sort) 的 s 字面冲突
                //   之前两个 hidden Button 都绑 `s` (不同 modifier) — SwiftUI 在某些 macOS 版本
                //   modifier-disambiguation 不稳, last-registered wins, 1 个 shortcut 静默失效
                Button("") { config.onToggleSidebar() }
                    .keyboardShortcut("\\", modifiers: [.command])
                    .hidden()

                // V5.12: ⌘0 清除评分 + ⌘1-⌘5 设为 N 星（仿 macOS Photos 标准）
                // V5.15: ⌘1-6 sidebar 已删——⌘0-5 独占
                //   ⌘D/⌘F 等给搜索/收藏之类——V5.7 已释放 ⌘F 槽位
                // V5.13：抽到 RatingShortcuts.routes 路由表，便于测试
                makeRatingButtons()

                // V4.7.0: ⌘Z 撤销 / ⌘⇧Z 重做 改由 Edit menu 接管（ImageGalleryApp.UndoRedoMenuButtons）
                //   之前这里有 hidden Button 触发 onUndo/onRedo
                //   现在移除——避免与 menu 双触发
                //   onUndo/onRedo 参数保留默认空实现，调用点不破坏
            }
        }
    }
}
