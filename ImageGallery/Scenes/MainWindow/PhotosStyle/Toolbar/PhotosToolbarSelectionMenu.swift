import SwiftUI

struct PhotosToolbarSelectionMenu: View {
    let selectedCount: Int
    let onRevealInFinder: () -> Void
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    let onMarkup: () -> Void

    var body: some View {
        Menu {
            Button(action: onRotateLeft) {
                Label("向左旋转", systemImage: "rotate.left")
            }
            .disabled(selectedCount == 0)

            Button(action: onRotateRight) {
                Label("向右旋转", systemImage: "rotate.right")
            }
            .disabled(selectedCount == 0)

            Divider()

            Button(action: onRevealInFinder) {
                Label("在 Finder 中显示", systemImage: "folder")
            }
            .disabled(selectedCount == 0)

            Button(action: onMarkup) {
                Label("标注", systemImage: "pencil.tip.crop.circle")
            }
            .disabled(selectedCount == 0)
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .controlSize(.small)
        .help(selectedCount == 0 ? "选择照片后可执行更多操作" : "更多操作（\(selectedCount) 项）")
    }
}
