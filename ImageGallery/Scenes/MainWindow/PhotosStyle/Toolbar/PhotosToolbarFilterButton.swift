import SwiftUI

struct PhotosToolbarFilterButton: View {
    @Binding var filterState: FilterState
    let folders: [Folder]
    let tags: [Tag]
    @Binding var showingFilter: Bool

    var body: some View {
        Button {
            showingFilter.toggle()
        } label: {
            Image(systemName: filterState.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
        .buttonStyle(.borderless)
        .controlSize(.small)
        .popover(isPresented: $showingFilter) {
            FilterPanelView(
                filterState: $filterState,
                folders: folders,
                tags: tags,
                onClose: { showingFilter = false }
            )
        }
        .help(filterState.isActive ? "筛选：\(filterState.activeCount) 项" : "筛选")
    }
}
