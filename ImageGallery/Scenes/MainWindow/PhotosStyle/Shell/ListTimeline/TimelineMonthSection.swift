//
//  TimelineMonthSection.swift
//  ImageGallery
//
//  Month section for the main-window timeline presentation.
//

import SwiftUI

// MARK: - 月 Section（V3.5.20 改：精简，去掉重复的年份）

struct TimelineMonthSection: View {
    let title: String
    let photos: [Photo]
    // V3.6.52: 2 let → 1 SelectionState
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // 月份 header（小一号字体 + secondary 色）
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Typography.headline.weight(.semibold))
                Spacer()
                Text(Copy.totalCount(photos.count))
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)
            }

            // 缩略图 grid
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(minimum: 60), spacing: Spacing.sm), count: 5),
                spacing: Spacing.sm
            ) {
                ForEach(photos) { photo in
                    TimelineThumbnail(
                        photo: photo,
                        isInMultiSelect: selection.contains(photo.id),
                        isActive: selection.singleSelectedID == photo.id
                    )
                    .onTapGesture { onTap(photo) }
                    .onTapGesture(count: 2) { onDoubleTap(photo) }
                }
            }
        }
    }
}
