import SwiftUI

struct NativePhotosToolbarSortMenu: View {
    @Binding var sortOption: SortOption

    var body: some View {
        ControlGroup {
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
                Label("排序", systemImage: "arrow.up.arrow.down")
            }
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .tint(Color.primary)
            .help("排序")
        }
        .controlSize(.regular)
        .tint(Color.primary)
    }
}
