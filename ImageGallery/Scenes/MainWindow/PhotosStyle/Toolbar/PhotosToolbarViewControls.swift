import SwiftUI

struct PhotosToolbarViewControls: ToolbarContent {
    @Binding var thumbnailSize: Double
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState
    @Binding var sortOption: SortOption
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            PhotosToolbarZoomControls(thumbnailSize: $thumbnailSize)

            PhotosToolbarViewModePicker(viewMode: $viewMode)

            PhotosToolbarFilterButton(
                filterState: $filterState,
                folders: folders,
                tags: tags,
                showingFilter: $showingFilter
            )

            PhotosToolbarSortMenu(sortOption: $sortOption)
        }
    }
}
