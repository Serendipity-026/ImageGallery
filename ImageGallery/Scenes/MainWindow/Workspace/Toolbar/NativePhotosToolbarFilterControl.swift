import SwiftUI

struct NativePhotosToolbarFilterControl: View {
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]
    let onCreateSmartFolder: () -> Void

    var body: some View {
        Button {
            showingFilter.toggle()
        } label: {
            Image(systemName: filterState.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .photosToolbarSymbol()
                .toolbarCountBadge(filterState.activeCount)
                // Keep the complete label hittable with and without a badge.
                .photosToolbarClusterControl()
        }
        .photosToolbarButtonControl(isActive: filterState.isActive || showingFilter)
        .accessibilityAddTraits(showingFilter ? .isSelected : [])
        .help(filterState.isActive ? Copy.activeFilterBadge(filterState.activeCount) : Copy.filter)
        .accessibilityIdentifier("libraryToolbarFilter")
        .accessibilityLabel(Text(Copy.a11yToolbarFilter))
        .accessibilityValue(
            filterState.isActive ? Copy.activeFilterBadge(filterState.activeCount) : Copy.a11yToolbarNoActiveFilters
        )
    }
}
