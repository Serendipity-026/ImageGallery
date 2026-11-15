import SwiftUI

struct NativePhotosToolbarFilterControl: View {
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]

    var body: some View {
        Button {
            showingFilter.toggle()
        } label: {
            Label(Copy.filter, systemImage: filterState.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .photosToolbarSymbol()
        }
        .photosToolbarButtonControl(isActive: filterState.isActive)
        .popover(isPresented: $showingFilter) {
            FilterPanelView(
                filterState: $filterState,
                folders: folders,
                tags: tags,
                onClose: { showingFilter = false }
            )
        }
        .help(filterState.isActive ? Copy.activeFilterBadge(filterState.activeCount) : Copy.filter)
        .accessibilityLabel(Copy.a11yToolbarFilter)
        .accessibilityValue(
            filterState.isActive ? Copy.activeFilterBadge(filterState.activeCount) : Copy.a11yToolbarNoActiveFilters
        )
    }
}
