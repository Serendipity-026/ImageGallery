import SwiftUI

struct NativePhotosToolbarSelectionControls: View {
    let actions: NativePhotosToolbarActions

    var body: some View {
        ControlGroup {
            Button(action: actions.rotateSelectionLeft) {
                Label("向左旋转", systemImage: "rotate.left")
            }
            .help("向左旋转")

            Button(action: actions.rotateSelectionRight) {
                Label("向右旋转", systemImage: "rotate.right")
            }
            .help("向右旋转")

            Button(action: actions.revealSelectionInFinder) {
                Label("在 Finder 中显示", systemImage: "folder")
            }
            .help("在 Finder 中显示")

            Button(action: actions.markupSelection) {
                Label("标注", systemImage: "pencil.tip.crop.circle")
            }
            .help("标注")
        }
        .labelStyle(.iconOnly)
        .controlSize(.regular)
    }
}
