import SwiftUI

struct NativePhotosToolbarSortMenu: View {
    @Binding var sortOption: SortOption

    var body: some View {
        Menu {
            Picker(Copy.a11yToolbarSortOptions, selection: $sortOption) {
                ForEach(SortOption.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label(Copy.sort, systemImage: "arrow.up.arrow.down")
                .photosToolbarSymbol()
        }
        // A non-default sort is an active state, matching the filter control's
        // accent treatment so the current ordering is visible at a glance.
        .photosToolbarMenuControl(isActive: sortOption != .defaultValue)
        .accessibilityIdentifier("libraryToolbarSort")
        .help(Copy.sortHelp(sortOption.label))
        .accessibilityLabel(Copy.a11yToolbarSortOptions)
        .accessibilityValue(sortOption.label)
    }
}
