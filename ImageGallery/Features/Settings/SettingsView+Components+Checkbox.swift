//
//  SettingsView+Components+Checkbox.swift
//  ImageGallery
//
//  V6.151.3: 抽 SettingsView+Components PhotosCheckbox → 独立 file
//    struct PhotosCheckbox: View (L28-L73, 46 行)
//      - V6.43 起点: Photos 风格 checkbox — SF Symbol 模拟 macOS Sonoma+ 蓝填充框
//      - 选中: `checkmark.square.fill` (蓝底白勾)
//      - 未选: `square` (灰框)
//      - 替代 .toggle 的 switch 样式 — macOS Photos 用 checkbox 而非 switch
//    之前在 SettingsView+Components.swift (跟 3 struct View 同 file, V6.151.2 抽走 PhotosRadioOption 后剩 167 行)
//    抽出理由: 3 struct 独立跨 file 抽 — 跟 V6.150 MainSplitToolbar 4 type 范式一致
//    范式: struct View 跨 file 抽 (跟 V6.151.1-2 范式一致)
//    0 业务改动, PhotosCheckbox 跨 file 可见
//
//  关联字段:
//    - SettingsView (Views/Settings) — multiple section 用 PhotosCheckbox 配 binding
//    - Surface (Design tokens) — 文本/背景色
//

import SwiftUI

struct PhotosCheckbox: View {
    let title: String
    let description: String?
    // V6.58 (audit P1.6): 改 @Binding 取代 Bool + onToggle 分离
    //   之前 caller 写 `$settings.X.wrappedValue` (Bool) + `onToggle: { settings.X.toggle() }`,
    //   外部 mutation (例如 reset()) 不会更新 checkbox 视觉 (因为没监听变化)
    //   现在 @Binding 直接绑, SwiftUI 自动追踪 source of truth
    @Binding var isOn: Bool
    // V6.58: @State 提到 struct 字段 (之前在 body 内是非 idiomatic)
    @State private var isHovered = false

    var body: some View {
        // V6.48: hover 反馈 — 跟 PhotosRadioOption + CategoryTabButton 一致
        //   未选 checkbox 悬停时 Surface.hover 浅背景 — 用户感觉"可点"
        //   选中时不显示 hover (避免视觉冲突)
        return Button {
            isOn.toggle()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Image(systemName: isOn ? IconNames.checkmarkSquareFill : "square")
                    .font(Typography.subheadline)
                    .foregroundStyle(isOn ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title)
                        .font(Typography.body)
                        .foregroundStyle(.primary)
                    if let description {
                        Text(description)
                            .font(Typography.caption)
                            .foregroundStyle(Surface.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: Spacing.md)
            }
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs)
            .background(
                isHovered && !isOn ? Surface.hover : .clear,
                in: RoundedRectangle(cornerRadius: Radius.sm)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
