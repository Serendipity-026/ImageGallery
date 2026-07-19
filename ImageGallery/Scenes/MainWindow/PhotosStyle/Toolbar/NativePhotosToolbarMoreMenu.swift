import SwiftUI

struct NativePhotosToolbarMoreMenu: View {
    let actions: NativePhotosToolbarActions

    var body: some View {
        Menu {
            Button(action: actions.mergeDuplicates) {
                Label(Copy.toolbarMergeDuplicates, systemImage: "checkmark.circle")
            }
        } label: {
            Label(Copy.toolbarMoreLabel, systemImage: "ellipsis")
        }
        .photosToolbarMenuControl()
        .accessibilityIdentifier("libraryToolbarMore")
        .help(Copy.toolbarMoreHelp)
    }
}
