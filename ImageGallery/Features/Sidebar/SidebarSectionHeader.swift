//
//  SidebarSectionHeader.swift
//  ImageGallery
//
//  V6.126 (R-13 a11y P2 i18n 收口 P2-10): 4 个 a11y 字面量 → Copy
//    之前 V6.95.5.4 P3-1 加的 4 字面量 (已展开 / 已折叠 / 点击折叠 / 点击展开) 走 i18n
//    4 个新 Copy key (a11ySectionExpanded / Collapsed / ExpandHint / CollapseHint)
//    DateSectionHeader P2-11 复用 a11ySectionExpanded/Collapsed — 0 新增 key
//    跟 V6.122 P0-a / V6.123 P0-b / V6.124 P0-c / V6.125 P1 / V6.126 P2-8/9/12 i18n 收口同 pattern
//    0 业务逻辑改动
//
//  V6.115 (R-15b follow-up): 从 SidebarView.swift 抽 SidebarSectionHeader 独立 file
//   抽完后 SidebarView.swift 781 → 695 行, sub-struct 集中到 Views/Sidebar/
//   (跟 R-1 Views/ 子目录化 + R-15a DetailView sub-struct 抽同 pattern, 0 业务逻辑改动)
//   SidebarSectionHeader 已是 internal struct (SidebarView.swift 主体是 internal), 0 access control 改动
//
//  (V6.95.4 + V6.95.8 sub-struct 原 commit 注释保留)
//

// V6.153: 加 `import SwiftUI` 修 V6.115 R-15b 抽 file 漏 import
//   跟 V6.150 MainSplitView / V6.150 TagChip / V6.150 ContentView+Sheets 同 pattern (抽 file 漏 cross-file 依赖)

import SwiftUI

// MARK: - V6.95.4 (visual V-2.4): SidebarSectionHeader — 4 个 DisclosureGroup label 共享
//   之前 4 处 hardcode:
//     - .padding(.top, 6) / .padding(.bottom, 2) — 跟 SidebarStyle.headerPaddingTop/Bottom 不一致
//     - 无 hover 反馈 (Photos 真版 sidebar section header 整行 hover 0.04 灰底)
//   1 个 view 处理 4 处:
//     - padding 走 SidebarStyle token (top: 10, bottom: 8, horizontal: 12)
//     - hover bg 0.04 opacity + RoundedRectangle(Radius.sm) — Photos 真版风格
//     - 点击 toggle DisclosureGroup isExpanded (Photos 真版 sidebar header 可点)
//     - VoiceOver 加 isExpanded trait + hint — accessibility 收口 (P2-4 提前)
struct SidebarSectionHeader: View {
    let title: String
    @Binding var isExpanded: Bool
    @State private var isHovered = false

    init(_ title: String, isExpanded: Binding<Bool>) {
        self.title = title
        self._isExpanded = isExpanded
    }

    var body: some View {
        // V6.P3.2 (Phase 3 sidebar 打磨, 2026-07-07): section header 加 chevron icon, 0→90° 旋转指示展开
        //   改前: 纯文字 title, .uppercase + bold + tracking (0.8) — 视觉锤够, 但展开/折叠方向无 hint
        //   改后: HStack { Text title; Spacer; Image chevron.right }
        //         chevron 旋转 0° (collapsed) → 90° (expanded), 跟 DisclosureGroup 系统 chevron 同范式
        //   范式: macOS Sonoma+ System Settings sidebar section header 都有 chevron,
        //         旋转方向跟系统一致 (右指代 collapsed, 下指代 expanded)
        //   0 业务改动: header tap toggle 已存在, chevron 纯视觉
        HStack(spacing: Spacing.xs) {
            Text(title)
                .font(SidebarStyle.headerFont)
                .foregroundStyle(SidebarStyle.headerColor)
                .textCase(.uppercase)
                .tracking(0.8)
            Spacer(minLength: 4)
            Image(systemName: IconNames.chevronRight)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(SidebarStyle.headerColor.opacity(0.7))
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                .animation(Animations.standard, value: isExpanded)
        }
        .padding(.horizontal, SidebarStyle.headerPaddingHorizontal)
        .padding(.top, SidebarStyle.headerPaddingTop)
        .padding(.bottom, SidebarStyle.headerPaddingBottom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: Radius.sm)
                .fill(Color.primary.opacity(isHovered ? 0.04 : 0.0))
                .padding(.horizontal, Spacing.xs)
        )
        .animation(Animations.standard, value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            isExpanded.toggle()
        }
        .accessibilityElement(children: .combine)
        // V6.95.5.4: 删 .isExpanded trait (不是 AccessibilityTraits 成员)
        //   改用 .accessibilityValue 表达展开状态 — VoiceOver 读"已展开"或"已折叠"
        .accessibilityValue(isExpanded ? Copy.a11ySectionExpanded : Copy.a11ySectionCollapsed)
        .accessibilityLabel(title)
        .accessibilityHint(isExpanded ? Copy.a11ySectionExpandHint : Copy.a11ySectionCollapseHint)
    }
}

// V6.95.8 (V-5 T8): Sidebar footer button — 3 个新建入口 (智能/文件夹/标签) 统一视觉锤
//   之前 3 个 footer 用 ButtonStyle(.plain) + Typography.sidebarCount, 跟普通 row 视觉无差
//   用户找不到"新建"入口
//   Photos 真版: footer button 用 secondary text color + 8pt opacity, 微妙但可识别
//   hover 升 1.0 opacity (标准 hover 反馈) + accent tint
//   抽 SidebarFooterButton 组件: 集中 8pt horizontal padding + 0.85 opacity + hover 视觉锤
