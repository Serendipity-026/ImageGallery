//
//  PhotosToolbarDeleteAction.swift
//  ImageGallery
//
//  The Library's destructive action keeps its own toolbar item.
//

import SwiftUI

/// A destructive action must never read as a step of the import/export pair,
/// so it lives in its own toolbar item instead of inside a shared control
/// group. The item stays mounted while the selection is empty — the button
/// disables rather than disappearing, so the toolbar's item positions are
/// stable whether or not photos are selected.
///
/// The button carries its own single-control cluster. A bare toolbar button
/// joins the shared background run of whatever sits next to it, which merged
/// Delete into the search field's pill and made a destructive action look like
/// a search accessory. Wrapping it in `PhotosToolbarCluster` gives it exactly
/// the standalone capsule the view-mode control uses.
struct PhotosToolbarDeleteAction: View {
    let hasSelection: Bool
    let onDelete: () -> Void

    var body: some View {
        PhotosToolbarCluster {
            Button(role: .destructive, action: onDelete) {
                Label(Copy.toolbarMoveToRecycleBin, systemImage: IconNames.trash)
                    .photosToolbarSymbol()
            }
            .photosToolbarButtonControl()
            .photosToolbarClusterControl()
            .disabled(!hasSelection)
            .help(Copy.toolbarMoveToRecycleBin)
            .accessibilityLabel(Copy.toolbarMoveToRecycleBin)
            .accessibilityIdentifier("libraryToolbarDelete")
        }
    }
}
