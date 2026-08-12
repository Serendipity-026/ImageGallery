//
//  PhotosListOrTimelinePane.swift
//  ImageGallery
//

import SwiftUI

/// Selects whether the shared pane renders the list or timeline presentation.
enum PhotoListOrTimelineKind {
    case list
    case timeline

    var displayName: String {
        switch self {
        case .list:     return Copy.layoutModeList
        case .timeline: return Copy.viewModeTimeline
        @unknown default: return Copy.layoutModeList
        }
    }
}

struct PhotoListOrTimelinePane: View {
    @Binding var selection: SelectionState
    let searchText: String
    let photos: [Photo]
    let metadataByPhotoID: [UUID: PhotoMetadataSnapshot]
    let kind: PhotoListOrTimelineKind
    let scrollAnchorPhotoID: String?
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        switch kind {
        case .list:
            PhotoListView(
                selection: $selection,
                photos: photos,
                searchText: searchText,
                metadataByPhotoID: metadataByPhotoID,
                onDoubleTap: onDoubleTap
            )
        case .timeline:
            PhotoTimelineView(
                photos: photos,
                metadataByPhotoID: metadataByPhotoID,
                selection: selection,
                scrollAnchorPhotoID: scrollAnchorPhotoID,
                onTap: onTap,
                onDoubleTap: onDoubleTap
            )
        }
    }
}
