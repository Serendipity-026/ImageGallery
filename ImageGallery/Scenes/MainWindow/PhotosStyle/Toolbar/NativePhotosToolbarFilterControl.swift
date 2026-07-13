import SwiftUI

struct NativePhotosToolbarFilterControl: View {
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]

    var body: some View {
        ControlGroup {
            Button {
                showingFilter.toggle()
            } label: {
                Label("筛选", systemImage: filterState.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .foregroundStyle(filterState.isActive ? Color.accentColor : Color.primary)
            .tint(filterState.isActive ? Color.accentColor : Color.primary)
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
        .controlSize(.regular)
    }
}
