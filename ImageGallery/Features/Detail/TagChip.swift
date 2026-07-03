// V6.153: 加 `import SwiftUI` 修 V6.115 R-15a 抽 file 漏 import
//   跟 V6.150 MainSplitView / V6.150 RatingStarsView / V6.150 ContentView+Sheets 同 pattern
//   (抽 file 漏 cross-file 依赖)
//   V6.150 评 V6.115 R-15a 系列抽 file 范式 — 多个 sub-struct 抽独立 file 时漏 import 一致
//   同时修 L1 注释块错放 struct 内部 (跟在 let 跟 @State 中间, 跟 RatingStarsView V6.150 修的同问题)
//   0 业务代码改动

import SwiftUI

struct TagChip: View {
    let tag: Tag
    let onRemove: () -> Void
    @State private var isHovered = false
//
//  V6.115 (R-15a follow-up): 从 DetailView.swift 抽 TagChip 独立 file
//   抽完后 DetailView.swift 788 → 627 行, sub-struct 集中到 Views/Detail/
//   (跟 R-1 Views/ 子目录化 + R-2 MainSplitToolbar 同 pattern, 0 业务逻辑改动)
//   access control: private struct TagChip -> internal (默认, 跨 file 可见)
//
//  V6.123 (R-13 a11y P0-b): 加 3 a11y modifier
//    - Circle() 装饰色块 decorative → .accessibilityHidden(true) (跟 EmptyStateView L199 backdrop 同 pattern)
//    - 整个 chip → .accessibilityLabel(Copy.a11yTagChip(tag.name)) 让 VoiceOver 朗读 "标签 旅行, 点击删除"
//    - remove button (xmark.circle.fill) → .accessibilityHint(Copy.a11yTagChipRemoveHint) 提示动作
//    0 业务逻辑改动
//

    private var tagColor: Color { Color(hex: tag.colorHex) }

    var body: some View {
        HStack(spacing: Spacing.xs) {
            // V6.123: 装饰色块 decorative, 不朗读
            Circle()
                .fill(tagColor)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            Text(tag.name)
                .font(Typography.caption)
                .foregroundStyle(tagColor.opacity(0.85))
            Button {
                onRemove()
            } label: {
                Image(systemName: IconNames.xmarkCircleFill)
                    .font(Typography.caption2)
                    .foregroundStyle(isHovered ? tagColor : .secondary)
            }
            .buttonStyle(.plain)
            // V6.123: remove button 提示 — Image 没文本 label, hint 补充动作
            .accessibilityHint(Copy.a11yTagChipRemoveHint)
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(tagColor.opacity(0.12), in: Capsule())
        .overlay(Capsule().stroke(tagColor.opacity(0.20), lineWidth: BorderWidth.hairline))
        .onHover { hovering in
            withAnimation(Animations.quick) {
                isHovered = hovering
            }
        }
        // V6.123: 整个 chip 当 1 个 element 朗读 "标签 旅行, 点击删除"
        //   .combine 聚合 child (Text + Button) 为 1, VoiceOver 进 chip 时朗读 label
        //   Button 仍然可单独 focus (跟 SidebarSectionHeader 同 pattern)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Copy.a11yTagChip(tag.name))
    }
}

// ─── 流式布局 ───
