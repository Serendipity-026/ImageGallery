//
//  ContentView+Body.swift
//  ImageGallery
//
//  ContentView body 1-line wrapper (V6.96.43 起点)
//  V6.96.43: 从 ContentView.swift 抽出 body 520 行
//    - var body: some View { bodyContent } (1-line wrapper) 留主 file (protocol requirement)
//    - var bodyContent 移到 extension (跨 file computed view 范式)
//    - SwiftUI 5.10+ 允许: protocol requirement body 在主 type, bodyContent 在 extension 是普通 computed property
//  V6.124 阶段 (audit C11 续作 — ContentView 收口 5 大段):
//    - V6.124.1: 抽 Bindable binding + 死代码清理 → +Bindings.swift
//    - V6.124.2: 抽主布局 + 3 pane → +Layout.swift
//    - V6.124.3: 抽 bodyContent 主入口 (清理 L26 重复) → +BodyContent.swift
//    主 file 548 → 23 (-96%), 跨 4 file 分散职责
//
//  V6.124.3 fix: 删 V6.96.43 bodyContent 抽段后的 L26 重复 `var bodyContent: some View {` 行
//    跟 V6.96.43 V6.96.43.1 fix 范式一致 — 收口死代码, 留唯一 bodyContent 起点
//

import SwiftUI

extension ContentView {
    // V6.169.19: 删重复 var body wrapper — 主 file ContentView.swift:193 已有 `var body: some View { bodyContent }` 协议 requirement
    //   之前 V6.124.3 / V6.96.43 拆 file 时漏删, Xcode 26.6 报 'invalid redeclaration of body'
    //   跟 V6.169.15 SettingsView+Body 修法同范式
}
