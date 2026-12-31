//
//  SidebarToolbarToggleButton.swift
//  ImageGallery
//

import SwiftUI

/// Leading toolbar control that replaces the system `NavigationSplitView`
/// sidebar toggle. It keeps the native item's slot and action, but paints the
/// same 32pt hover cell as every other Photos toolbar button instead of the
/// glass bezel macOS draws around the system control.
struct SidebarToolbarToggleButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(Copy.Navigation.toolbarToggleSidebar, systemImage: IconNames.sidebarLeading)
                .photosToolbarSymbol()
        }
        .photosToolbarButtonControl()
        .help(Copy.Navigation.toolbarToggleSidebar)
        .accessibilityLabel(Copy.Navigation.toolbarToggleSidebar)
        .accessibilityIdentifier("mainSidebarToggleButton")
        .frame(width: 36, height: 52)
    }
}
