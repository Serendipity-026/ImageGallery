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
            Label(Copy.filter, systemImage: filterState.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .photosToolbarSymbol()
        }
        .photosToolbarButtonControl(isActive: filterState.isActive)
        .badge(
            filterState.isActive
                ? Text("\(filterState.activeCount)").font(Typography.caption2.monospacedDigit())
                : nil
        )
        .help(filterState.isActive ? Copy.activeFilterBadge(filterState.activeCount) : Copy.filter)
        .accessibilityIdentifier("libraryToolbarFilter")
        .accessibilityLabel(Copy.a11yToolbarFilter)
        .accessibilityValue(
            filterState.isActive ? Copy.activeFilterBadge(filterState.activeCount) : Copy.a11yToolbarNoActiveFilters
        )
    }
}
