//
//  PhotosToolbarDeleteAction.swift
//  ImageGallery
//
//  The Library's destructive action inside the primary-actions cluster.
//

import SwiftUI

/// Marks the destructive action as its own hover target while sharing the
/// primary-actions toolbar slot. The button stays mounted while the selection
/// is empty — it disables rather than disappearing, so the cluster's control
/// positions remain stable whether or not photos are selected.
///
/// The nested single-control cluster preserves Delete's standalone hit cell
/// and hover shape; without it the destructive glyph reads as an ungrouped
/// accessory of the adjacent import/export buttons.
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
