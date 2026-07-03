//
//  DetailTagsCard.swift
//  ImageGallery
//
//  V6.129 (UI refactor): 从 DetailView.swift 抽 tagsCard computed view
//    跟 V6.115 R-15a (RatingStarsView / TagChip / FlowLayout) 范式一致
//
//  接收 photo + onAddTagTap (触发 add tag alert) + onRemoveTag (支持 undo 的 remove)
//  不持有 @State, 0 业务逻辑改动
//

import SwiftUI

/// Detail panel tags card: 标签列表 + add button
///   之前 DetailView.tagsCard
internal struct DetailTagsCard: View {
    let photo: Photo
    let onAddTagTap: () -> Void
    let onRemoveTag: (Tag) -> Void

    var body: some View {
        DetailCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Text(Copy.tagLabel)
                        .font(Typography.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        onAddTagTap()
                    } label: {
                        Image(systemName: IconNames.plusCircle)
                            .font(Typography.body)
                            .foregroundStyle(.tint)
                    }
                    .buttonStyle(.borderless)
                    .help(Copy.addTag)
                }

                if photo.tags.isEmpty {
                    HStack {
                        Image(systemName: IconNames.tag)
                            .font(Typography.caption)
                            .foregroundStyle(.tertiary)
                        Text(Copy.addTagHint)
                            .font(Typography.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, Spacing.xs)
                } else {
                    FlowLayout(spacing: Spacing.xsPlus) {
                        ForEach(photo.tags) { tag in
                            TagChip(tag: tag) {
                                onRemoveTag(tag)
                            }
                        }
                    }
                }
            }
        }
    }
}
