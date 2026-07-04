//
//  SettingsView+Body.swift
//  ImageGallery
//
//  V6.140.3: 抽 SettingsView var body + 2 action handler → SettingsView+Body.swift
//    跟 V6.127.3 + V6.137.1 PhotoThumbnailView+Body 范式一致 — 跨 file 抽 @ViewBuilder var + private func
//    抽 2 段 (L71-L209 + L211-L230, 共 159 行) — 业务 view 主体 + action handlers
//    var body: VStack(spacing: 0) 顶部 tab + ScrollView + 5 category switch + 各种 modifier
//    0 业务逻辑改动, 0 调用方变化 (var body 协议 requirement 仍由 1-line wrapper 在主 file 满足)
//
//  关联字段:
//    - SettingsView 主 struct (主 file) — var body 1-line wrapper { bodyContent } 协议 requirement
//    - SettingsCategory (SettingsView+Types.swift V6.140.1 抽) — body 内 switch 5 case
//    - SettingsMetrics (SettingsView+Types.swift V6.140.1 抽) — titleSubtitleGap
//    - CategoryTabBar (主 file? — 还在主 file, V6.140 暂不抽) — 顶部 tab bar
//    - 5 sub-view (SettingsView+General/+Appearance+About+AccentSwatch/+Library+Language/+Panels) — body switch 调用
//    - UserSettings (Model) — settings 参数
//    - PhotoStorage.shared / NSWorkspace — openDataFolder action
//    - .emptyTrashRequested (SettingsView+Types.swift V6.140.1 抽) — emptyTrash action 发通知
//    - Copy.settingsTitle / .settingsResetConfirmTitle (i18n) — 文案
//

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension SettingsView {
    // V6.169.15: `var body` -> `var bodyContent` — 主 file 已有 `var body: some View { bodyContent }` 协议 wrapper, +Body 是 bodyContent 业务实现
    var bodyContent: some View {
        // V6.87: NavigationSplitView → VStack(spacing: 0) — 取消 sidebar, 顶部 tab + 单列内容
        //   跟 macOS Sonoma+ System Settings Preferences 真版顶部 tab 模式一致
        //   VStack(spacing: 0) 让 tab bar 跟内容间无缝衔接 (跟 macOS 真版 Preferences 一致)
        //   保留 V6.86.0/1/2/3/4/5/6/8 全部 polish (Form+GroupBox / 28pt 大标题 / outline icon / 大底部呼吸 / asymmetric transition / About 页 help link)
        VStack(spacing: 0) {
            // 顶部 tab bar — 替代 V6.86 NavigationSplitView sidebar
            //   7 个 SettingsCategory 横排, ScrollView(.horizontal) 紧凑窗口可滚动
            //   ScrollViewReader 自动滚到选中 tab (V6.47 lesson)
            //   .background(.bar) 跟 macOS Sonoma+ System Settings 真版 toolbar 视觉一致 (V6.50)
            CategoryTabBar(selection: selectedCategory)

            // 内容区 (原 V6.86 detail ScrollView 整体保留)
            ScrollView {
                // V6.90.6: VStack spacing Spacing.md (12pt) → Spacing.lg (16pt)
                //   Form+GroupBox section 间间距 16pt 跟 macOS Sonoma+ System Preferences 多 section 页面视觉锤一致
                //   之前 12pt 紧凑, 视觉分组弱; 改 16pt 让每个 row + section 间视觉分组更清晰
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    VStack(alignment: .leading, spacing: SettingsMetrics.titleSubtitleGap) {
                        // V6.91.4: detail 顶部 chrome 简化 — 28pt semibold → .title2 (22pt regular)
                        //   原 V6.86.3 改 28pt semibold 跟 macOS Sonoma+ Photos Preferences 真版一致
                        //   但 macOS 真版 System Settings 顶部是 22pt regular (Photos 是 28pt — 两个真版不一致)
                        //   用户实测觉得装饰性过高, 跟 System Settings 路线 (顶部 segmented) 视觉不协调
                        //   改 .title2 (22pt regular) 视觉克制, 跟 segmented 24pt 高度比例协调
                        //   不加 Typography token (跟 V6.86.3 决策一致 — 22pt 是装饰性特殊)
                        Text(selectedCategory.wrappedValue.title)
                            .font(Typography.title2)
                            .foregroundStyle(.primary)
                        // V6.91.4: subtitle 字号 caption (11pt) → body (13pt)
                        //   原 11pt 在 22pt title 下面视觉对比过强, 像 "title + tiny subtitle"
                        //   改 13pt 后 title 跟 subtitle 视觉层级更平滑 (22pt + 13pt 比例自然)
                        //   跟 macOS Sonoma+ System Settings 真版 detail 顶部 1:1
                        Text(selectedCategory.wrappedValue.subtitle)
                            .font(Typography.body)
                            .foregroundStyle(Surface.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // V6.88.3: title 跟 subtitle 间距 Spacing.xs (4pt) → SettingsMetrics.titleSubtitleGap (Spacing.sm = 8pt)
                    //   28pt title + 11pt subtitle 之间需要更多呼吸空间 (真版约 6-10pt)
                    //   复用已有 SettingsMetrics.titleSubtitleGap = 8pt, 跟 AboutSettingsView 标题一致
                    //   整体 padding bottom Spacing.md (12pt) → Spacing.lg (16pt) — title 跟内容卡片视觉分组更清晰
                    .padding(.bottom, Spacing.lg)
                    Group {
                        // V6.304 (P0 大重构 — Settings 5 categories 步骤 6): switch 5 case 全部改用新 view
                        //   旧 view 删: AppearanceSettingsView / LanguageSettingsView / AboutSettingsView
                        //   新 view: ThumbnailSettingsView (V6.301) / ImportSettingsView (V6.302) / AdvancedSettingsView (V6.303) / LibrarySettingsView (重写)
                        switch selectedCategory.wrappedValue {
                        case .general:
                            GeneralSettingsView(
                                settings: settings,
                                onResetAll: { showingResetConfirm = true }
                            )
                        case .library:
                            LibrarySettingsView(settings: settings)
                        case .import:
                            ImportSettingsView(settings: settings)
                        case .thumbnail:
                            ThumbnailSettingsView(settings: settings)
                        case .advanced:
                            AdvancedSettingsView()
                        // V6.206.2: @unknown default 兜底 — 未来 SettingsCategory 加新 case 走 .general
                        @unknown default:
                            GeneralSettingsView(
                                settings: settings,
                                onResetAll: { showingResetConfirm = true }
                            )
                        }
                    }
                    .id(selectedCategory.wrappedValue)
                    // V6.91.2: 删 V6.86.8 加的 asymmetric scale + opacity transition (跟 macOS Sonoma+ System Settings 真版对齐)
                    //   V6.86.8 让切换 '浮上来' (scale 0.96→1.0 + opacity 0→1, 200ms ease-out)
                    //   但 macOS 真版 System Settings 切换 category 是即时切换 (无 transition, 无 scale)
                    //   主动写 transition 反而 '装', 不像 macOS 真版
                    //   删 .transition + .animation — 走 segmented 系统 widget 的即时切换
                    //   .id(selectedCategory) 保留 — 防止 SwiftUI 复用 view 状态 (跨 category)
                }
                // V6.86.6: 详情底部 32pt 呼吸空间 — 跟 macOS Sonoma+ System Settings 一致
                //   原来 .padding(Spacing.xl) 顶部/左右 20pt, 底部 20pt — 最后一行 row 贴窗底 20pt
                //   改后 .padding(.bottom, Spacing.xl + 32) = 52pt — 视觉呼吸
                //   (ScrollView 内 Spacer(minLength:) 不撑空间, 用 .padding 累加实现)
                // V6.88.3: .padding(.top, Spacing.xl) (20pt) → Spacing.xxl (24pt)
                //   tab bar 60pt + Divider 1pt → 内容顶部 24pt 视觉呼吸
                //   跟 macOS Sonoma+ System Settings 真版 detail 顶部距离一致 (24-28pt)
                // V6.90.5: .padding(.top, Spacing.xxl) (24pt) → Spacing.lg (16pt) — chrome 整合
                //   segmented 60pt + Divider tint 0.3 1pt → 内容顶部 16pt 视觉呼吸
                //   让 chrome 跟 detail 视觉上是一体, 跟 macOS Sonoma+ System Preferences 真版一致
                // V6.95.20 (V-6 P1 T5): 详情底部 52pt → 44pt (Spacing.xl + Spacing.xxl)
                //   System Settings 实际 24-32pt (V6.86.6 估的 32 略松)
                //   改 20+24=44pt — 视觉呼吸保留, 小窗口利用率更高
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.xl + Spacing.xxl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // V6.91.3: window minimum 540×420 视觉建议 — 跟 macOS Sonoma+ System Settings 真版一致
        //   原 V6.47 520×400 略小, segmented 5 categories 在 520pt 宽度可能挤
        //   改 540×420 让 segmented + 28pt title + section content 完美 fit
        //   SwiftUI Settings scene 自动管理 window 大小, .frame minWidth/minHeight 是视觉建议
        .frame(minWidth: 540, minHeight: 420)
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
