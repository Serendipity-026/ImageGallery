import SwiftUI

struct NativePhotosToolbarSortMenu: View {
    @Binding var sortOption: SortOption

    var body: some View {
        Menu {
            Picker(Copy.Accessibility.a11yToolbarSortOptions, selection: $sortOption) {
                ForEach(SortOption.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label(Copy.Navigation.sort, systemImage: "arrow.up.arrow.down")
                .photosToolbarSymbol()
        }
        // A non-default sort is an active state, matching the filter control's
        // accent treatment so the current ordering is visible at a glance.
        .photosToolbarMenuControl(isActive: sortOption != .defaultValue)
        .accessibilityIdentifier("libraryToolbarSort")
        .help(Copy.Accessibility.sortHelp(sortOption.label))
        .accessibilityLabel(Copy.Accessibility.a11yToolbarSortOptions)
        .accessibilityValue(sortOption.label)
    }
}
