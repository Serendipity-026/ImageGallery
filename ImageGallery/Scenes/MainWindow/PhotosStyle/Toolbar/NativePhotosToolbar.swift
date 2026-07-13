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
        ToolbarItem(placement: .primaryAction) {
            NativePhotosToolbarViewModeMenu(viewMode: $viewMode)
        }

        ToolbarItem(placement: .primaryAction) {
            NativePhotosToolbarZoomControls(thumbnailSize: $thumbnailSize)
        }

        ToolbarItem(placement: .primaryAction) {
            NativePhotosToolbarFilterControl(
                filterState: $filterState,
                showingFilter: $showingFilter,
                folders: folders,
                tags: tags
            )
        }

        ToolbarItem(placement: .primaryAction) {
            NativePhotosToolbarSortMenu(sortOption: $sortOption)
        }

        if selectedCount > 0 {
            ToolbarItem(placement: .primaryAction) {
                NativePhotosToolbarSelectionControls(actions: actions)
            }
        }

        ToolbarItem(placement: .primaryAction) {
            NativePhotosToolbarMoreMenu(
                selectedCount: selectedCount,
                isInDuplicatesMode: isInDuplicatesMode,
                actions: actions
            )
        }
    }
}
