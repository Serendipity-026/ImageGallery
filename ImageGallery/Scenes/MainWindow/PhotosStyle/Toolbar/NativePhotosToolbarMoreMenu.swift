import SwiftUI

struct NativePhotosToolbarMoreMenu: View {
    let selectedCount: Int
    let isInDuplicatesMode: Bool
    let actions: NativePhotosToolbarActions

    var body: some View {
        Menu {
            selectionCommands
        } label: {
            Label("更多", systemImage: "ellipsis.circle")
        }
        .labelStyle(.iconOnly)
        .controlSize(.regular)
        .tint(Color.primary)
        .help(selectedCount == 0 ? "更多" : "更多（\(selectedCount) 项）")
    }

    @ViewBuilder
    private var selectionCommands: some View {
        if isInDuplicatesMode {
            Button(action: actions.mergeDuplicates) {
                Label("每组重复图保留最新", systemImage: "checkmark.circle")
            }
        }

        Button(action: actions.rotateSelectionLeft) {
            Label("向左旋转", systemImage: "rotate.left")
        }
        .disabled(selectedCount == 0)

        Button(action: actions.rotateSelectionRight) {
            Label("向右旋转", systemImage: "rotate.right")
        }
        .disabled(selectedCount == 0)

        Button(action: actions.revealSelectionInFinder) {
            Label("在 Finder 中显示", systemImage: "folder")
        }
        .disabled(selectedCount == 0)

        Button(action: actions.markupSelection) {
            Label("标注", systemImage: "pencil.tip.crop.circle")
        }
        .disabled(selectedCount == 0)
    }
}
