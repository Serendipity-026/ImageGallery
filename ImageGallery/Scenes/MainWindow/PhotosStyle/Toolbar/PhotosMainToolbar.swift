import SwiftUI

struct PhotosMainToolbar: ToolbarContent {
    @Binding var showSidebar: Bool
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
        ToolbarItem(placement: .navigation) {
            Button {
                showSidebar.toggle()
            } label: {
                Label("显示或隐藏侧边栏", systemImage: "sidebar.left")
            }
            .help("显示或隐藏侧边栏")
        }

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

            if isInDuplicatesMode {
                Button(action: actions.mergeDuplicates) {
                    Label("保留最新", systemImage: "checkmark.circle")
                }
            }

            PhotosToolbarSelectionMenu(
                selectedCount: selectedCount,
                onRevealInFinder: actions.revealSelectionInFinder,
                onRotateLeft: actions.rotateSelectionLeft,
                onRotateRight: actions.rotateSelectionRight,
                onMarkup: actions.markupSelection
            )
        }

        ToolbarItem(placement: .primaryAction) {
            PhotosToolbarSearchField(
                searchText: $searchText,
                onSearchSubmit: actions.submitSearch
            )
        }
    }
}
