//
//  EmptyStateView+Body.swift
//  ImageGallery
//
//  V6.149.1: 抽 EmptyStateView sub-view 主体 (nativeBody + customBody + backdropIcon + actionLabel + actionButtons) → +Body.swift
//    private var nativeBody (L88-L119, 32 行): ContentUnavailableView 风格 (macOS 15+)
//    private var customBody (L120-L187, 68 行): VStack + backdropIcon + title + subtitle + actionButtons
//    private var backdropIcon (L188-L200, 13 行): 圆形 backdrop + SF Symbol icon
//    private func actionLabel (L201-L209, 9 行): Action → Label/Text
//    private var actionButtons (L210-L233, 24 行): primary + secondary HStack
//    之前在 EmptyStateView.swift (主 file, 318 行, 全部 sub-view 逻辑在同一 struct 内)
//    抽出理由: 146 行 sub-view 主体跨 file 抽 — 跟 V6.127 PhotoCellContent+Body 范式一致
//      主 file 只留 struct + Style + Action + stored property + @State + var body wrapper + 计算属性 (backdropFill/iconTint) + #Preview
//      单一职责: sub-view 渲染 (+Body.swift) vs 主 file (数据/配置) vs Preview (展示验证, V6.149.2 抽)
//    范式: extension 跨 file 抽 computed var / func (跟 V6.127 PhotoCellContent+Body 范式一致)
//    0 业务改动, sub-view 逻辑跨 file 可见
//
//  关联字段:
//    - EmptyStateView struct (主 file) — stored property + Style + Action
//    - Surface / Typography / Spacing / SheetMetrics / IconNames (Design tokens) — 配色/字号/spacing/icon 名
//    - NSApp.applicationIconImage (AppKit) — showAppIcon=true 时用真实 app icon (V6.96.19 P2-3 polish)
//

import SwiftUI
import AppKit

extension EmptyStateView {
    
    // V6.169.20: private -> internal — 主 file 调 (V6.169.18 漏扫 private computed var)
    var nativeBody: some View {
        ContentUnavailableView {
            // V6.96.19 (P2-3 polish): showAppIcon=true → Label 用 NSApp.applicationIconImage
            //   替代通用 SF Symbol, 首启动场景强化产品识别度
            //   icon source 切换: Image(nsImage:) 跟 Image(systemName:) Label 行为一致
            //   优先 NSApp.applicationIconImage (主线程读安全), nil → fallback SF Symbol
            if showAppIcon, let appIcon = NSApp.applicationIconImage {
                Label {
                    Text(title)
                } icon: {
                    Image(nsImage: appIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 64, height: 64)
                }
                .foregroundStyle(Surface.textPrimary)
            } else {
                Label(title, systemImage: icon)
                    .foregroundStyle(Surface.textPrimary)
            }
        } description: {
            if let subtitle {
                Text(subtitle)
                    .font(Typography.body)
                    .foregroundStyle(Surface.textSecondary)
            }
        } actions: {
            actionButtons
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // V6.169.20: private -> internal — 主 file 调 (V6.169.18 漏扫 private computed var)
    var customBody: some View {
        VStack(spacing: Spacing.xxl) {
            backdropIcon

            VStack(spacing: Spacing.xs) {
                // V6.96.12 (P0-3 polish): title 字号 22pt medium → 28pt medium
                //   之前: Typography.title = Font.title2 + semibold = 22pt semibold
                //     在 100pt backdrop icon 下面视觉重量不够 — 标题"被压住"
                //   Photos 真版空状态 (Finder/Photos/System Settings): 28pt medium
                //     跟 100pt 圆形 icon 视觉比例协调 (~28% icon 高度)
                //   改: Font.title (28pt medium) 取代 Typography.title (22pt semibold)
                //   不走 token 化 (Typography.title 是 panel title, 22pt 是 panel 上下文)
                //   空状态 28pt 是装饰性特殊, 直接 Font.title 字面量即可
                //   保持 multilineTextAlignment center — 多行标题居中
                Text(title)
                    .font(Font.title)
                    .foregroundStyle(Surface.textPrimary)
                    .multilineTextAlignment(.center)
                if let subtitle {
                    Text(subtitle)
                        .font(Typography.body)
                        .foregroundStyle(Surface.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // V6.96.12 (P1-A polish): 副标题容器 maxWidth 360pt → 400pt
            //   之前 V6.61: 360pt 是 13pt body 文本 + 1.5-2 行的舒适宽度
            //   改 28pt title 之后 (P0-3), 标题 28pt 占空间多, 副标题 maxWidth 360 偏紧
            //   Photos 真版空状态: subtitle 宽度 ~30% 比 title 宽
            //   28pt title + 13pt subtitle 比例自然 → 400pt 视觉舒展, 不撑爆布局
            .frame(maxWidth: 400)

            if primaryAction != nil || secondaryAction != nil {
                // V6.61: CTA 横向——次左 / 主右,符合 macOS 按钮次序惯例
                HStack(spacing: Spacing.sm) {
                    if let secondaryAction {
                        Button(action: secondaryAction.onTap) {
                            actionLabel(secondaryAction)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                    }
                    if let primaryAction {
                        Button(action: primaryAction.onTap) {
                            actionLabel(primaryAction)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        // V6.446 (P2 polish): primaryAction 真快捷键 (caller 配 primaryActionShortcut)
                        //   SwiftUI 的 .keyboardShortcut 是 View 修饰符, 不能挂 Optional — 必须拆 if-let
                        //   AppKit 会跟 menu ⌘O 同 binder — SwiftUI 同 shortcut 多处绑定, 后注册覆盖前者
                        //   权衡: CTA 真快捷键需要 caller 显式短路 (PhotoGridEmptyState 当前不传, 走 menu 单一来源)
                        //   字段保留 primaryActionShortcut — 未来其他场景能用 (e.g. ⌘N for new folder)
                        .modifier(EmptyStateViewPrimaryActionShortcut(shortcut: primaryActionShortcut))
                    }
                }
            }
        }
        .padding(Spacing.xxl)
        .scaleEffect(appeared ? 1 : 0.92)
        .opacity(appeared ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { withAnimation(Animations.medium) { appeared = true } }
    }

    // MARK: - 视觉子组件

    /// V6.61 NEW: 圆形软色背景 + 居中 icon——Photos.app 风格空状态视觉锤
    ///   V6.95.19 (V-6 P0 T4): 圆形 120→100 + icon 56→48
    ///     之前偏大, 紧贴 panel/sheet 边缘时显"撑满", 视觉重量过重
    ///     Photos 真版 100-110pt 圆形 + 48pt icon 更 sutil
    ///     跟 Typography.heroBackdropIcon 同步缩 (token 化统一改)
    ///   圆形 fill 由 style 派生 (accent 12% / neutral 6% / warning 12% / destructive 12%)
    private var backdropIcon: some View {
        ZStack {
            Circle()
                .fill(backdropFill)
                .frame(width: 100, height: 100)
            Image(systemName: icon)
                .font(Typography.heroBackdropIcon)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(iconTint)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func actionLabel(_ action: Action) -> some View {
        if let systemImage = action.systemImage {
            Label(action.label, systemImage: systemImage)
        } else {
            Text(action.label)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        if primaryAction != nil || secondaryAction != nil {
            HStack(spacing: Spacing.sm) {
                if let secondaryAction {
                    Button(action: secondaryAction.onTap) {
                        actionLabel(secondaryAction)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
                if let primaryAction {
                    Button(action: primaryAction.onTap) {
                        actionLabel(primaryAction)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
        }
    }

    // MARK: - 样式解析
}

// V6.446 (P2 polish, 2026-07-05): EmptyStateView primaryAction KeyboardShortcut 修饰符
//   SwiftUI .keyboardShortcut 不能直接挂 Optional, 抽 ViewModifier 拆 2 支
//   - nil 短路 — primaryActionShortcut 默认 nil 时 0 修饰, 0 编译错
//   - 非 nil 真挂 — 跟 system menu (File > Import... ⌘O) 同一快捷键时, SwiftUI 优先后者;
//                  我们的 menu 已经挂 (ImageGalleryApp+Body.swift L113), 主调方不传即 0 冲突
//   字段保留: 0 新调用方改动 (EmptyStateView primaryActionShortcut 默认 nil, 现有 2 个 #Preview 不受影响)
//   范式: V6.323 @unchecked Sendable 范式 + V6.376 NotificationCenter 信号通路 (假如未来 Action 接收 keyboardShortcut 也走同 pattern)
private struct EmptyStateViewPrimaryActionShortcut: ViewModifier {
    let shortcut: KeyboardShortcut?
    func body(content: Content) -> some View {
        if let shortcut {
            content.keyboardShortcut(shortcut)
        } else {
            content
        }
    }
}
