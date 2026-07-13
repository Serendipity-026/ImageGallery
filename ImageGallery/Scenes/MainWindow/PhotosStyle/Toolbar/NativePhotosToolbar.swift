import SwiftUI

struct NativePhotosToolbar: ToolbarContent {
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]
    let selectedCount: Int
    let isInDuplicatesMode: Bool
    let actions: NativePhotosToolbarActions

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            NativePhotosToolbarViewModeMenu(viewMode: $viewMode)
            NativePhotosToolbarZoomControls(thumbnailSize: $thumbnailSize)
            NativePhotosToolbarFilterControl(
                filterState: $filterState,
                showingFilter: $showingFilter,
                folders: folders,
                tags: tags
            )
            NativePhotosToolbarSortMenu(sortOption: $sortOption)
        }

        if selectedCount > 0 {
            ToolbarItemGroup(placement: .primaryAction) {
                NativePhotosToolbarSelectionControls(actions: actions)
            }
        }

        if isInDuplicatesMode {
            ToolbarItem(placement: .primaryAction) {
            NativePhotosToolbarMoreMenu(
                actions: actions
            )
            }
        }
    }
}
