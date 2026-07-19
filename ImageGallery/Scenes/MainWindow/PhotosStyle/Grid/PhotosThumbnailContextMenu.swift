import SwiftUI

struct PhotosThumbnailContextMenu: View {
    let onRevealInFinder: () -> Void
    let onRelink: () -> Void
    let showsRelink: Bool
    let onDelete: () -> Void

    var body: some View {
        Button(action: onRevealInFinder) {
            Label(Copy.revealInFinder, systemImage: "folder")
        }

        if showsRelink {
            Button(action: onRelink) {
                Label(Copy.relinkOriginalPhoto, systemImage: "arrow.triangle.2.circlepath")
            }
        }

        Button(role: .destructive, action: onDelete) {
            Label(Copy.delete, systemImage: "trash")
        }
    }
}
