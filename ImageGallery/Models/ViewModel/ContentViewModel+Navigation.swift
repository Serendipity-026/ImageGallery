//
//  ContentViewModel+Navigation.swift
//  ImageGallery
//
//  V6.119.1: 抽 sidebar 导航 back/forward/history 业务到独立 file
//    跟 V6.118 (Toast/Error/Selection) 同范式 — 跨 file extension, 主 file 留 0 业务
//    3 func: goBack / goForward / pushSidebarHistory
//    行为 0 改 — 只搬位置, 0 access control 调整 (extension 跟主 class 同 module 可见)
//
//  关联字段 (主 file):
//    - sidebarSelection: SidebarSelection? (L88)
//    - backStack / forwardStack / isNavigating: @ObservationIgnored (L99-108)
//    主 file 留 sidebarSelection 字段 + 2 栈 + flag, V6.119.1 不动它们
//

import Foundation
import SwiftUI

extension ContentViewModel {

    /// V6.96.17 (P0-2): sidebar 导航 back — Photos 真版 toolbar back button 范式
    ///   backStack pop 一个 → sidebarSelection = 它
    ///   之前 sidebarSelection 推入 forwardStack (用户可以 forward 回到刚 back 的)
    ///   行为 0 改 — 只动 2 个栈, sidebarSelection 走同 setter
    func goBack() {
        guard let prev = backStack.popLast() else { return }
        if let current = sidebarSelection {
            forwardStack.append(current)
        }
        isNavigating = true
        sidebarSelection = prev
        isNavigating = false
    }

    /// V6.96.17 (P0-2): sidebar 导航 forward — Photos 真版 toolbar forward button 范式
    ///   forwardStack pop 一个 → sidebarSelection = 它
    ///   之前 sidebarSelection 推入 backStack
    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let current = sidebarSelection {
            backStack.append(current)
        }
        isNavigating = true
        sidebarSelection = next
        isNavigating = false
    }

    /// V6.96.17 (P0-2): 记录 sidebar 访问历史 — ContentView 调
    ///   每次用户主动切 sidebar section, push 旧值到 backStack, 清 forwardStack
    ///   主动切: back/forward button 不算 (它们直接 pop 不 push)
    ///   Photos 真版: 切 sidebar section push 到 history, back 按钮能回退
    func pushSidebarHistory(_ oldSelection: SidebarSelection?) {
        // V6.176.5: 去重 — 连续 50 次切到同 section 不应堆 50 个相同 entry
        //   之前每次 push 都无脑 append, 50 cap 会弹前面的"真"历史 (跟 V6.176.5 目的相悖)
        if backStack.last != oldSelection {
            // backStack 不爆栈 — 最多 50 个 (够日常用, 防止 memory)
            if backStack.count >= 50 { backStack.removeFirst() }
            backStack.append(oldSelection)
        }
        forwardStack.removeAll()
    }
}
