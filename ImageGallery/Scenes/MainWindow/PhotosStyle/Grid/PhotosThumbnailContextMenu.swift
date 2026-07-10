import SwiftUI

struct PhotosThumbnailContextMenu: View {
    let onRevealInFinder: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onRevealInFinder) {
            Label("在 Finder 中显示", systemImage: "folder")
        }

        Button(role: .destructive, action: onDelete) {
            Label("删除", systemImage: "trash")
        }
    }
}
