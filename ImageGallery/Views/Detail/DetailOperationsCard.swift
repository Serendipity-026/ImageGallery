//
//  DetailOperationsCard.swift
//  ImageGallery
//
//  V6.129 (UI refactor): 从 DetailView.swift 抽 operationsCard computed view
//    跟 V6.115 R-15a (RatingStarsView / TagChip / FlowLayout) 范式一致
//
//  V5.8: 5 颗 ⭐ 点选条 (取代 V5.7 砍掉的"收藏"按钮)
//  V5.7: 砍"收藏"和"在 Finder 中显示"两个按钮
//   只保留"删除"——最关键的危险操作必须显眼
//

import SwiftUI

/// Detail panel operations card: rating picker + delete button
///   之前 DetailView.operationsCard
internal struct DetailOperationsCard: View {
    let onDelete: () -> Void
    @ViewBuilder var ratingRow: () -> DetailRatingPickerRow

    var body: some View {
        DetailCard {
            VStack(spacing: Spacing.md) {
                // V5.8: 5 颗 ⭐ 点选条
                ratingRow()
                // V5.7: 3 按钮 → 1 按钮（删除）——单按钮 fullWidth 占满
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: IconNames.trash)
                        Text(Copy.delete)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                // V6.123: 删除 button 提示可撤销
                .accessibilityHint(Copy.a11yDeletePhoto)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

