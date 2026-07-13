//
//  PhotoTimelineView.swift
//  ImageGallery
//
//  Photos-style timeline presentation for the main window: year → month → thumbnails.
//

import SwiftUI

// MARK: - Timeline view

struct PhotoTimelineView: View {
    let photos: [Photo]
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    private var yearGroups: [PhotoTimelineYearGroup] {
        PhotoTimelineGrouping.makeYearGroups(from: photos)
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
