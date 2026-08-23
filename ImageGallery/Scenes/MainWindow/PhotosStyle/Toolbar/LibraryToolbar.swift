import SwiftUI

/// Library-only toolbar surface. Keeping this adapter explicit prevents grid
/// controls from leaking into viewer and recycle-bin window modes.
struct LibraryToolbar: ToolbarContent {
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]
    let selectedCount: Int
    let isSelectionFavorited: Bool
    let isInDuplicatesMode: Bool
    let actions: NativePhotosToolbarActions
    @Binding var searchText: String
    @Binding var isSearchFocused: Bool
    let onSearchSubmit: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void

    var body: some ToolbarContent {
        NativePhotosToolbar(
            thumbnailSize: $thumbnailSize,
            sortOption: $sortOption,
            viewMode: $viewMode,
            filterState: $filterState,
            showingFilter: $showingFilter,
            folders: folders,
            tags: tags,
            selectedCount: selectedCount,
            isSelectionFavorited: isSelectionFavorited,
            isInDuplicatesMode: isInDuplicatesMode,
            actions: actions,
            searchText: $searchText,
            isSearchFocused: $isSearchFocused,
            onSearchSubmit: onSearchSubmit,
            zoomIn: zoomIn,
            zoomOut: zoomOut
        )
    }
}
