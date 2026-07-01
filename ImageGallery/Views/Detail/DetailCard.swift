//
//  DetailCard.swift
//  ImageGallery
//
//  V6.117 (R-7 follow-up): 从 DetailView.swift 抽 DetailCard 独立 file
//   抽完后 DetailView.swift 642 → 588 行, helper 集中到 Views/Detail/ 利于 preview + 测试
//   跟 R-15a 抽 RatingStarsView/TagChip/FlowLayout 同 pattern, 0 业务逻辑改动
//   access control: private func detailCard<Content> -> internal struct DetailCard<Content: View>
//   (默认, 跨 file 可见, caller 改成 DetailCard { ... })
//

import SwiftUI

/// 通用卡片容器
///
/// V3.5.21 原版：cardBackground 填充 + 0.5pt cardBorder 描边
/// V4.5.0 重写：删双层背景 + 边框
///   原因：detail panel 已用 .regularMaterial 整体 vibrancy，再加 cardBackground 是
///        双层背景叠加 → 4 个 card 形成 4 个浅灰圆角 + 4 圈细灰边 = 「卡片浅框」幽灵
///        （与 V4.4.5 cell 浅框同源）
///   现在：仅保留 padding，分隔靠外层 VStack(spacing: Spacing.md) 自然间距
///        + 各 card 内部字体层级（headline / secondary / caption）形成视觉层次
///        Photos.app detail panel 同款做法
struct DetailCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    init(@ViewBuilder _ content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        // V4.35.x: leading 16pt / trailing 20pt——右侧多 4pt 呼吸空间
        //   旧 .padding(.horizontal, Spacing.lg) 双向 16pt → 内容右侧贴 material 右边缘显局促
        //   改不对称 padding → 内容视觉"靠左内缩"，与 material 右边缘留 4pt 空白
        //   保持 detail panel material 满宽贴窗口边（Photos 风格），仅内容内缩
        content()
            .padding(.leading, Spacing.lg)     // 16pt
            .padding(.trailing, Spacing.xl)    // 20pt
            .padding(.vertical, Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
