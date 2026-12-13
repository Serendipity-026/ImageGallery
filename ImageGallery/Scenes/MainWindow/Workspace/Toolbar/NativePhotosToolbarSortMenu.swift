import SwiftUI

struct NativePhotosToolbarSortMenu: View {
    @Binding var sortOption: SortOption

    var body: some View {
        Menu {
            ForEach(SortOption.allCases) { option in
                Button {
                    sortOption = option
                } label: {
                    if option == sortOption {
                        Label(option.label, systemImage: "checkmark")
                    } else {
                        Text(option.label)
                    }
                }
            }
        } label: {
            Label(Copy.sort, systemImage: "arrow.up.arrow.down")
                .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.dense)
        }
        // A non-default sort is an active state, matching the filter control's
        // accent treatment so the current ordering is visible at a glance.
        .photosToolbarMenuControl(isActive: sortOption != .defaultValue)
        .help(Copy.sortHelp(sortOption.label))
        .accessibilityLabel(Copy.a11yToolbarSortOptions)
        .accessibilityValue(sortOption.label)
    }
}
