//
//  MainSplitView+Helpers.swift
//  ImageGallery
//
//  V6.126.1: 抽 SidebarWidthKey (V6.96.35.1.1 sidebar 列宽 v2 写回) 到独立 file
//    跟 V6.119-125 范式平行 — private struct 抽 file (跟 struct View 抽 file 范式一致)
//    0 业务改动, 1 PreferenceKey 抽走
//
//  关联字段:
//    - MainSplitView.swift L290-305 (GeometryReader 测 sidebar 实际 width + preference key)
//    - MainSplitView.swift L370-378 (onPreferenceChange 写 @AppStorage → UserDefaults)
//

import Foundation
import SwiftUI


// V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): SidebarWidthKey PreferenceKey
//   v1 (V6.96.35.1) 已实现启动恢复 UserDefaults saved 列宽, 但运行时拖动不写回 (macOS 14 NavigationSplitView 不暴露 column width binding API)
//   v2 路径 (V6.96.35.1.1 实现): GeometryReader 包裹 sidebar 测实际渲染宽度 + PreferenceKey 报 width + onPreferenceChange 写 @AppStorage → UserDefaults
//   范式: macOS Photos.app NSSplitView autosaveName 内部机制, SwiftUI 14+ 没暴露 → 用 PreferenceKey 间接实现
//   0 视觉变化 (写回是后台动作, 视觉 drag 跟 v1 一致)
//   0 调用方变化 (sidebar content 0 改, NavigationSplitView 配置 0 改)
struct SidebarWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 220
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// V6.458.5 (P2 fix, 2026-07-06): 撤回 audit 误判 — ToolbarToggledKey 不是孤儿
//   之前 audit 报告 #6 怀疑 "0 处使用 Environment(\.toolbarToggled)" — 实际 grep 找到 4 处 caller:
//     - PhotoToolbarButtonStyle.swift:34-37 (EnvironmentValues.toolbarToggled get/set)
//     - PhotoToolbarButtonStyle.swift:42 (@Environment 消费)
//     - PhotoToolbarFilter.swift:71,136 (.environment(\.toolbarToggled, ...) 写入)
//     - ToolbarIconStyle.swift:20 注释引用
//   ToolbarToggledKey 跟 SidebarWidthKey 一样是有用的 EnvironmentKey, 保留
struct ToolbarToggledKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

