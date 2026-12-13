import SwiftUI

struct RecycleBinToolbarActions {
    let restoreSelected: () -> Void
    let requestPermanentDeleteSelected: () -> Void
    let requestEmptyTrash: () -> Void
}

/// Destructive and recovery actions scoped to Recently Deleted. Library-only
/// rating, filter, sort, and search controls are intentionally absent.
struct RecycleBinToolbar: CustomizableToolbarContent {
    let selectedCount: Int
    let trashedCount: Int
    let actions: RecycleBinToolbarActions

    var body: some CustomizableToolbarContent {
        if selectedCount > 0 {
            // These two actions describe the current selection. Keep them in
            // one native control group so they read as a local choice, while
            // the broader "Empty Trash" command remains visibly separate.
            PhotosToolbarGroupItem(id: "recycleBin.selection") {
                PhotosToolbarCluster {
                    Button(action: actions.restoreSelected) {
                        Label(Copy.restoreSelected, systemImage: IconNames.arrowUturnBackward)
                            .photosToolbarSymbol()
                    }
                    .photosToolbarButtonControl()
                    .photosToolbarClusterControl()
                    .help(Copy.restoreSelected)
                    .accessibilityIdentifier("recycleBinToolbarRestore")

                    Button(role: .destructive, action: actions.requestPermanentDeleteSelected) {
                        Label(Copy.permanentlyDeleteSelected, systemImage: IconNames.trashFill)
                            .photosToolbarSymbol()
                    }
                    .photosToolbarButtonControl()
                    .photosToolbarClusterControl()
                    .help(Copy.permanentlyDeleteSelected)
                    .accessibilityIdentifier("recycleBinToolbarDelete")
                }
            }
        }

        if trashedCount > 0 {
            PhotosToolbarGroupItem(id: "recycleBin.empty") {
                PhotosToolbarCluster {
                    Button(role: .destructive, action: actions.requestEmptyTrash) {
                        Label(Copy.emptyRecycleBinAction, systemImage: IconNames.trashSlash)
                            .photosToolbarSymbol()
                    }
                    .photosToolbarButtonControl()
                    .photosToolbarClusterControl()
                    .help(Copy.emptyRecycleBinAction)
                    .accessibilityIdentifier("recycleBinToolbarEmpty")
                }
            }
        }
    }
}
