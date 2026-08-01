//
//  PhotoTimelineView.swift
//  ImageGallery
//
//  Photos-style timeline presentation for the main window: year → month → thumbnails.
//

import SwiftUI

// MARK: - Timeline view

struct PhotoTimelineView: View {
    let yearGroups: [PhotoTimelineYearGroup]
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    init(
        photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadata] = [:],
        selection: SelectionState,
        onTap: @escaping (Photo) -> Void,
        onDoubleTap: @escaping (Photo) -> Void
    ) {
        self.yearGroups = PhotoTimelineGrouping.makeYearGroups(
            from: photos,
            metadataByPhotoID: metadataByPhotoID
        )
        self.selection = selection
        self.onTap = onTap
        self.onDoubleTap = onDoubleTap
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xxl) {
                ForEach(yearGroups) { yearGroup in
                    TimelineYearSection(
                        yearGroup: yearGroup,
                        selection: selection,
                        onTap: onTap,
                        onDoubleTap: onDoubleTap
                    )
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.xl)
        }
        .background(Surface.canvas)
    }
}
