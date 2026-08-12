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
    let scrollAnchorPhotoID: String?
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    init(
        photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        selection: SelectionState,
        scrollAnchorPhotoID: String? = nil,
        onTap: @escaping (Photo) -> Void,
        onDoubleTap: @escaping (Photo) -> Void
    ) {
        self.yearGroups = PhotoTimelineGrouping.makeYearGroups(
            from: photos,
            metadataByPhotoID: metadataByPhotoID
        )
        self.selection = selection
        self.scrollAnchorPhotoID = scrollAnchorPhotoID
        self.onTap = onTap
        self.onDoubleTap = onDoubleTap
    }

    var body: some View {
        ScrollViewReader { proxy in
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
            .onAppear { revealAnchor(with: proxy) }
            .onChange(of: scrollAnchorPhotoID) { _, _ in revealAnchor(with: proxy) }
        }
        .background(Surface.canvas)
    }

    private func revealAnchor(with proxy: ScrollViewProxy) {
        guard let id = scrollAnchorPhotoID.flatMap(UUID.init(uuidString:)) else { return }
        // Avoid animating a presentation switch: the selected photo should be
        // immediately visible, not travel across a long timeline.
        withTransaction(Transaction(animation: nil)) {
            proxy.scrollTo(id, anchor: .center)
        }
    }
}
