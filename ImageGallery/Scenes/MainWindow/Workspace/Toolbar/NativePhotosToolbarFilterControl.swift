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
        }
        .photosToolbarButtonControl(isActive: filterState.isActive || showingFilter)
        .activeToolMark(showingFilter)
        .accessibilityAddTraits(showingFilter ? .isSelected : [])
        .help(filterState.isActive ? Copy.Feedback.activeFilterBadge(filterState.activeCount) : Copy.Navigation.filter)
        .accessibilityIdentifier("libraryToolbarFilter")
        .accessibilityLabel(Text(Copy.Accessibility.a11yToolbarFilter))
        .accessibilityValue(
            filterState.isActive ? Copy.Feedback.activeFilterBadge(filterState.activeCount) : Copy.Accessibility.a11yToolbarNoActiveFilters
        )
    }
}
