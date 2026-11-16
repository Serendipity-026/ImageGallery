//
//  PhotosToolbarDocumentActions.swift
//  ImageGallery
//
//  Library document actions that belong in the window toolbar rather than
//  only in the File and Edit menus.
//

import SwiftUI

/// Import and Export share the mirrored arrow pair, so they read as one
/// semantic pair and stay mounted as one native control group. The control
/// never unmounts: Export disables while the selection is empty, which keeps
/// every toolbar item to its right from jumping when the first photo is
/// selected. Delete is deliberately *not* part of this pair — a destructive
/// action keeps its own toolbar item so its weight stays visible and it never
/// reads as a third step of the import/export flow.
struct PhotosToolbarDocumentActions: View {
    let hasSelection: Bool
    let onImport: () -> Void
    let onExport: () -> Void

    var body: some View {
        PhotosToolbarCluster {
            Button(action: onImport) {
                Label(Copy.toolbarImport, systemImage: IconNames.squareAndArrowDown)
                    .photosToolbarSymbol()
            }
            .photosToolbarButtonControl()
            .photosToolbarClusterControl()
            .help(Copy.toolbarImport)
            .accessibilityLabel(Copy.toolbarImport)
            .accessibilityIdentifier("libraryToolbarImport")

            Button(action: onExport) {
                Label(Copy.toolbarExport, systemImage: IconNames.squareAndArrowUp)
                    .photosToolbarSymbol()
            }
            .photosToolbarButtonControl()
            .photosToolbarClusterControl()
            .disabled(!hasSelection)
            .help(Copy.toolbarExport)
            .accessibilityLabel(Copy.toolbarExport)
            .accessibilityIdentifier("libraryToolbarExport")
        }
    }
}
