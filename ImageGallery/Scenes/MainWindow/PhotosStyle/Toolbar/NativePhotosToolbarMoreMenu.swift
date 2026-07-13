import SwiftUI

struct NativePhotosToolbarMoreMenu: View {
    let actions: NativePhotosToolbarActions

    var body: some View {
        Menu {
            Button(action: actions.mergeDuplicates) {
                Label(Copy.toolbarMergeDuplicates, systemImage: "checkmark.circle")
            }
        } label: {
            Label(Copy.toolbarMoreLabel, systemImage: "ellipsis.circle")
        }
        .labelStyle(.iconOnly)
        .controlSize(.regular)
        .tint(Color.primary)
        .help(Copy.toolbarMoreHelp)
    }
}
