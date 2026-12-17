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
                .overlay(alignment: .topTrailing) {
                    if filterState.isActive {
                        Text("\(filterState.activeCount)")
                            .font(Typography.toolbarFilterBadge)
                            .foregroundStyle(Surface.countBadgeForeground)
                            .padding(.horizontal, Spacing.xs)
                            .frame(minWidth: 14, minHeight: 14)
                            .background(Capsule().fill(Surface.countBadgeBackground))
                            .offset(x: 6, y: -6)
                            .accessibilityHidden(true)
                    }
                }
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
