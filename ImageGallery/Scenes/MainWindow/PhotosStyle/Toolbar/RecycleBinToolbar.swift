import SwiftUI

struct RecycleBinToolbarActions {
    let restoreSelected: () -> Void
    let permanentlyDeleteSelected: () -> Void
    let requestEmptyTrash: () -> Void
}

/// Destructive and recovery actions scoped to Recently Deleted. Library-only
/// favorite, rating, filter, sort, and search controls are intentionally absent.
struct RecycleBinToolbar: ToolbarContent {
    let selectedCount: Int
    let trashedCount: Int
    let actions: RecycleBinToolbarActions

    var body: some ToolbarContent {
        if selectedCount > 0 {
            ToolbarItem(id: "recycleBin.restore", placement: .primaryAction) {
                Button(action: actions.restoreSelected) {
                    Label(Copy.restoreSelected, systemImage: IconNames.arrowUturnBackward)
                }
                .photosToolbarButtonControl()
                .accessibilityIdentifier("recycleBinToolbarRestore")
            }

            ToolbarItem(id: "recycleBin.delete", placement: .primaryAction) {
                Button(role: .destructive, action: actions.permanentlyDeleteSelected) {
                    Label(Copy.permanentlyDeleteSelected, systemImage: IconNames.trashFill)
                }
                .photosToolbarButtonControl()
                .accessibilityIdentifier("recycleBinToolbarDelete")
            }
        }

        if trashedCount > 0 {
            ToolbarItem(id: "recycleBin.empty", placement: .primaryAction) {
                Button(role: .destructive, action: actions.requestEmptyTrash) {
                    Label(Copy.emptyRecycleBinAction, systemImage: IconNames.trashSlash)
                }
                .photosToolbarButtonControl()
                .accessibilityIdentifier("recycleBinToolbarEmpty")
            }
        }
    }
}
