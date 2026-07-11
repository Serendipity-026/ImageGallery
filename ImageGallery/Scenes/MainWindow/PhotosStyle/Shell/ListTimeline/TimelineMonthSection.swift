//
//  TimelineMonthSection.swift
//  ImageGallery
//
//  Month section for the main-window timeline presentation.
//

import SwiftUI

// MARK: - Month section

struct TimelineMonthSection: View {
    let title: String
    let photos: [Photo]
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Typography.headline.weight(.semibold))
                Spacer()
                Text(Copy.totalCount(photos.count))
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)
            }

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
