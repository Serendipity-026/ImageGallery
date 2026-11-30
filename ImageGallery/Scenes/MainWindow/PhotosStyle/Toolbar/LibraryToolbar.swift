import SwiftUI

/// Library-only toolbar surface. Keeping this adapter explicit prevents grid
/// controls from leaking into viewer and recycle-bin window modes.
struct LibraryToolbar: CustomizableToolbarContent {
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]
    let onCreateSmartFolder: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void

    var body: some CustomizableToolbarContent {
        NativePhotosToolbar(
            thumbnailSize: $thumbnailSize,
            sortOption: $sortOption,
            viewMode: $viewMode,
            filterState: $filterState,
            showingFilter: $showingFilter,
            folders: folders,
            tags: tags,
            onCreateSmartFolder: onCreateSmartFolder,
            zoomIn: zoomIn,
            zoomOut: zoomOut
        )
    }
}
