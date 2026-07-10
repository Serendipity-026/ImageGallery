import SwiftUI

struct PhotosToolbar: View {
    @Binding var showSidebar: Bool
    @Binding var searchText: String
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState

    let folders: [Folder]
    let tags: [Tag]
    let title: String
    let selectedCount: Int
    let isInDuplicatesMode: Bool
    let onSearchSubmit: (String) -> Void
    let onMergeDuplicates: () -> Void
    let onRevealInFinder: () -> Void
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    let onMarkup: () -> Void

    @State private var showingFilter = false

    var body: some View {
        HStack(spacing: 12) {
            Button {
                showSidebar.toggle()
            } label: {
                Image(systemName: "sidebar.left")
            }
            .buttonStyle(.borderless)
            .help("显示或隐藏侧边栏")

            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .frame(minWidth: 72, alignment: .leading)

            Divider().frame(height: 20)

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
                Button(action: onMergeDuplicates) {
                    Label("保留最新", systemImage: "checkmark.circle")
                }
                .buttonStyle(.borderless)
            }

            PhotosToolbarSelectionMenu(
                selectedCount: selectedCount,
                onRevealInFinder: onRevealInFinder,
                onRotateLeft: onRotateLeft,
                onRotateRight: onRotateRight,
                onMarkup: onMarkup
            )

            Spacer(minLength: 16)

            PhotosToolbarSearchField(
                searchText: $searchText,
                onSearchSubmit: onSearchSubmit
            )
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(.bar)
    }
}
