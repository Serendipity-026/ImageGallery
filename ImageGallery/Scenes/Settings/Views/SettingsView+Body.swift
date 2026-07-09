//
//  SettingsView+Body.swift
//  ImageGallery
//
//  V6.140.3: 抽 SettingsView var body + 2 action handler → SettingsView+Body.swift
//  V6.318: 设置窗口改为 macOS 原生 TabView + Form(.grouped) 结构
//
//  关联字段:
//    - SettingsView 主 struct (主 file) — var body 1-line wrapper { bodyContent } 协议 requirement
//    - SettingsCategory (SettingsView+Types.swift V6.140.1 抽) — TabView 4 case
//    - 4 sub-view (General / Library / Thumbnail(Viewing) / Advanced) — TabView 内容
//    - UserSettings (Model) — settings 参数
//    - PhotoStorage.shared / NSWorkspace — openDataFolder action
//    - Copy.settingsTitle / .settingsResetConfirmTitle (i18n) — 文案
//

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension SettingsView {
    // V6.169.15: `var body` -> `var bodyContent` — 主 file 已有 `var body: some View { bodyContent }` 协议 wrapper, +Body 是 bodyContent 业务实现
    var bodyContent: some View {
        TabView(selection: selectedCategory) {
            GeneralSettingsView(
                settings: settings,
                onResetAll: { showingResetConfirm = true }
            )
            .tabItem { Label(SettingsCategory.general.title, systemImage: SettingsCategory.general.icon) }
            .tag(SettingsCategory.general)

            LibrarySettingsView(settings: settings)
                .tabItem { Label(SettingsCategory.library.title, systemImage: SettingsCategory.library.icon) }
                .tag(SettingsCategory.library)

            ThumbnailSettingsView(settings: settings)
                .tabItem { Label(SettingsCategory.viewing.title, systemImage: SettingsCategory.viewing.icon) }
                .tag(SettingsCategory.viewing)

            AdvancedSettingsView()
                .tabItem { Label(SettingsCategory.advanced.title, systemImage: SettingsCategory.advanced.icon) }
                .tag(SettingsCategory.advanced)
        }
        .frame(minWidth: 560, minHeight: 460)
        .scenePadding()
        .tabViewStyle(.automatic)
        // V6.86.2: 删 V6.51 加的 .scaleEffect + .opacity + .onAppear window 入场动画
        //   macOS Sonoma+ System Settings / Photos Preferences 窗口入场是系统自动 crossfade
        //   主动写 scale (0.98→1.0) 反而暴露"非真版" — 让系统接管即可
        //   视觉对比: 打开 Settings 跟打开系统设置完全一致 (无 scale, 系统 crossfade)
        .navigationTitle(Copy.settingsTitle)
        // V6.86.5: 完全删 V6.41 加的右下角 ⓘ help 浮层 (10 行)
        //   原 V6.41 .overlay(alignment: .bottomTrailing) 是手画伪浮层, 跟 macOS Sonoma+ System Settings 真版风格不一致
        //   Apple System Settings 的 Help 是 About 页底部的 link row, 不是手画 widget
        //   删 .overlay — helpDocs 链接改在 About 页底部突出展示 (V6.86.5 AboutSettingsView 改)
        // V6.45: 改用 .alert (macOS 真版 dialog window) — 替代 iOS 风格 .confirmationDialog sheet
        //   macOS Photos 用真 dialog, 不是从底部弹的 action sheet
        .alert(
            Copy.settingsResetConfirmTitle,
            isPresented: $showingResetConfirm
        ) {
            Button(Copy.settingsResetConfirmAction, role: .destructive) {
                settings.reset()
            }
            Button(Copy.cancel, role: .cancel) {}
        } message: {
            Text(Copy.settingsResetConfirmMessage)
        }
        // V6.70: 删 Reset Onboarding alert — OnboardingView 取消
    }
}
