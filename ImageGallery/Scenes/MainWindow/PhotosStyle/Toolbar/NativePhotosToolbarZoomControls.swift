import SwiftUI

struct NativePhotosToolbarZoomControls: View {
    let thumbnailSize: Double
    let zoomIn: () -> Void
    let zoomOut: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button {
                zoomOut()
            } label: {
                Label(Copy.a11yToolbarZoomOut, systemImage: "minus.magnifyingglass")
                    .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.magnifyingGlass)
            }
            .photosToolbarButtonControl()
            .photosToolbarClusterControl()
            .accessibilityIdentifier("libraryToolbarZoomOut")
            .accessibilityLabel(Copy.a11yToolbarZoomOut)
            .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)
            .help(Copy.a11yToolbarZoomOut)

            Button {
                zoomIn()
            } label: {
                Label(Copy.a11yToolbarZoomIn, systemImage: "plus.magnifyingglass")
                    .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.magnifyingGlass)
            }
            .photosToolbarButtonControl()
            .photosToolbarClusterControl()
            .accessibilityIdentifier("libraryToolbarZoomIn")
            .accessibilityLabel(Copy.a11yToolbarZoomIn)
            .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
            .help(Copy.a11yToolbarZoomIn)
        }
    }
}
