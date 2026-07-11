import SwiftUI

struct PhotosToolbarSelectionActions: ToolbarContent {
    let selectedCount: Int
    let isInDuplicatesMode: Bool
    let actions: PhotosToolbarSelectionActionSet

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if isInDuplicatesMode {
                Button(action: actions.mergeDuplicates) {
                    Label("保留最新", systemImage: "checkmark.circle")
                }
                .controlSize(.small)
                .help("每组重复图保留最新一张")
            }

            PhotosToolbarSelectionMenu(
                selectedCount: selectedCount,
                onRevealInFinder: actions.revealSelectionInFinder,
                onRotateLeft: actions.rotateSelectionLeft,
                onRotateRight: actions.rotateSelectionRight,
                onMarkup: actions.markupSelection
            )
        }
    }
}
