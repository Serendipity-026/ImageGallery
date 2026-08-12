import SwiftUI

struct TimelineDaySection: View {
    let title: String
    let photos: [Photo]
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Typography.subheadline.weight(.semibold))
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
                        isActive: selection.singleSelectedID == photo.id,
                        onSelect: { onTap(photo) },
                        onOpen: { onDoubleTap(photo) }
                    )
                    .id(photo.id)
                }
            }
        }
    }
}
