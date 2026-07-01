//
//  InfoRow.swift
//  ImageGallery
//
//  V6.117 (R-7 follow-up): 从 DetailView.swift 抽 InfoRow 独立 file
//   抽完后 DetailView.swift 642 → 588 行, helper 集中到 Views/Detail/ 利于 preview + 测试
//   跟 R-15a 抽 RatingStarsView/TagChip/FlowLayout 同 pattern, 0 业务逻辑改动
//   access control: private func infoRow -> internal struct InfoRow
//   (默认, 跨 file 可见, caller 改成 InfoRow(icon:text:mono:))
//

import SwiftUI

/// 信息行（图标 + 文字）
/// V6.52 (design polish): icon font caption(11pt) → caption2 — icon 二级化不抢字段值
///   字段值用 .primary (之前已对), 视觉层级 icon < value 更清晰
struct InfoRow: View {
    let icon: String
    let text: String
    let mono: Bool

    init(icon: String, text: String, mono: Bool = false) {
        self.icon = icon
        self.text = text
        self.mono = mono
    }

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: icon)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .frame(width: 14)
            if mono {
                Text(text)
                    .font(Typography.captionMono)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(text)
                    .font(Typography.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
