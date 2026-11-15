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
        .photosToolbarMenuControl()
        .help(Copy.sort)
        .accessibilityLabel(Copy.a11yToolbarSortOptions)
        .accessibilityValue(sortOption.label)
    }
}
