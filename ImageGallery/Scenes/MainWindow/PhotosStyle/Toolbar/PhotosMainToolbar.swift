import SwiftUI

struct PhotosMainToolbar: ToolbarContent {
    @Binding var searchText: String
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]
    let selectedCount: Int
    let isInDuplicatesMode: Bool
    let actions: PhotosToolbarActions

    var body: some ToolbarContent {
        PhotosToolbarViewControls(
            thumbnailSize: $thumbnailSize,
            viewMode: $viewMode,
            filterState: $filterState,
            sortOption: $sortOption,
            showingFilter: $showingFilter,
            folders: folders,
            tags: tags
        )

        PhotosToolbarSelectionActions(
            selectedCount: selectedCount,
            isInDuplicatesMode: isInDuplicatesMode,
            actions: actions
        )

        PhotosToolbarSearchItem(
            searchText: $searchText,
            onSearchSubmit: actions.submitSearch
        )
    }
}
