import SwiftUI

/// Viewer chrome for Recently Deleted deliberately exposes only recovery,
/// irreversible removal, return, and the canvas navigation controls.
struct RecycleBinViewerToolbarActions {
    let dismiss: () -> Void
    let restore: () -> Void
    let requestPermanentDelete: () -> Void
}

struct RecycleBinViewerToolbar: CustomizableToolbarContent {
    let actions: RecycleBinViewerToolbarActions
    let isEnabled: Bool

    var body: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "recycleBinViewer.back", placement: .navigation) {
            PhotosToolbarCluster {
                Button(action: actions.dismiss) {
                    Label(Copy.viewerToolbarBackLabel, systemImage: "chevron.backward")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.viewerToolbarBackLabel)
                .accessibilityIdentifier("recycleBinViewerToolbarBack")
            }
        }

        // The viewer uses the same selection-action grouping as the recycle
        // bin grid, so entering a photo does not make recovery and removal
        // look like unrelated toolbar modes.
        PhotosToolbarGroupItem(id: "recycleBinViewer.selection") {
            PhotosToolbarCluster {
                Button(action: actions.restore) {
                    Label(Copy.restoreSelected, systemImage: IconNames.arrowUturnBackward)
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.restoreSelected)
                .accessibilityIdentifier("recycleBinViewerToolbarRestore")
                .disabled(!isEnabled)

                Button(role: .destructive, action: actions.requestPermanentDelete) {
                    Label(Copy.permanentlyDeleteSelected, systemImage: IconNames.trashFill)
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.permanentlyDeleteSelected)
                .accessibilityIdentifier("recycleBinViewerToolbarDelete")
                .disabled(!isEnabled)
            }
        }
    }
}
