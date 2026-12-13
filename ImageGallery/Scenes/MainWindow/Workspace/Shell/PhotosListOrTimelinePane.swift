//
//  PhotoListPane.swift
//  ImageGallery
//

import SwiftUI

/// Plain Return/Space consistently opens a photo; modified key combinations
/// remain available to macOS and app-level command routing.
nonisolated enum PhotoBrowsingActivationPolicy {
    static func shouldOpen(modifiers: EventModifiers) -> Bool {
        modifiers.isEmpty
    }
}

/// Dedicated native table presentation for the library's list mode.
struct PhotoListPane: View {
    @Binding var selection: SelectionState
    let searchText: String
    let photos: [Photo]
    let metadataByPhotoID: [UUID: PhotoMetadataSnapshot]
    /// Shares the leading visible photo with the grid so changing the library
    /// presentation preserves the user's reading position instead of merely
    /// preserving selection.
    @Binding var scrollAnchorPhotoID: String?
    /// The grid records this when leaving the Viewer so every browsing
    /// presentation can return keyboard input to the same current photo.
    let keyboardFocusRestoreID: UUID?
    let contextMenuActions: NativePhotoContextMenuActions
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        PhotoListView(
            selection: $selection,
            photos: photos,
            searchText: searchText,
            metadataByPhotoID: metadataByPhotoID,
            scrollAnchorPhotoID: Binding(
                get: { scrollAnchorPhotoID.flatMap(UUID.init(uuidString:)) },
                set: { scrollAnchorPhotoID = $0?.uuidString }
            ),
            keyboardFocusRestoreID: keyboardFocusRestoreID,
            contextMenuActions: contextMenuActions,
            onDoubleTap: onDoubleTap
        )
    }
}
