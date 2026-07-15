import SwiftUI

struct PhotosThumbnailContextMenu: View {
    let onRevealInFinder: () -> Void
    let onRelink: () -> Void
    let showsRelink: Bool
    let onDelete: () -> Void

    var body: some View {
        Button(action: onRevealInFinder) {
            Label("在 Finder 中显示", systemImage: "folder")
        }

        if showsRelink {
            Button(action: onRelink) {
                Label("重新定位原片…", systemImage: "arrow.triangle.2.circlepath")
            }
        }

        Button(role: .destructive, action: onDelete) {
            Label("删除", systemImage: "trash")
        }
    }
}
