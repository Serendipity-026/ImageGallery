//
//  PhotoListOrTimelinePane.swift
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
    let folder: Folder?
    let tag: Tag?
    let searchText: String
    let filterUnfiled: Bool
    let filterDuplicates: Bool
    let filterRecent7Days: Bool
    let filterLargeFiles: Bool
    let filterInTrash: Bool
    let selectedFolderIDs: Set<UUID>
    let selectedTagIDs: Set<UUID>
    let selectedShapes: Set<PhotoShape>
    let filterMinRating: Int
    let sortOption: SortOption
    let photos: [Photo]
    let kind: PhotoListOrTimelineKind
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        switch kind {
        case .list:
            PhotoListView(
                photos: photos,
                selection: selection,
                searchText: searchText,
                onTap: onTap,
                onDoubleTap: onDoubleTap
            )
        case .timeline:
            PhotoTimelineView(
                photos: photos,
                selection: selection,
                onTap: onTap,
                onDoubleTap: onDoubleTap
            )
        }
    }
}
