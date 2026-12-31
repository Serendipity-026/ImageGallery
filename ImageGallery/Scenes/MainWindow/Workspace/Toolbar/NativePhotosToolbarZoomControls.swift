import SwiftUI

struct NativePhotosToolbarZoomControls: View {
    enum Direction { case out, `in` }
    let direction: Direction
    let thumbnailSize: Double
    let zoomIn: () -> Void
    let zoomOut: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            if direction == .out {
            Button {
                zoomOut()
            } label: {
                Label(Copy.Accessibility.a11yToolbarZoomOut, systemImage: "minus.magnifyingglass")
                    .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.magnifyingGlass)
            }
            .photosToolbarButtonControl()
            .accessibilityIdentifier("libraryToolbarZoomOut")
            .accessibilityLabel(Copy.Accessibility.a11yToolbarZoomOut)
            .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)
            .help(Copy.Accessibility.a11yToolbarZoomOut)

            } else {
            Button {
                zoomIn()
            } label: {
                Label(Copy.Accessibility.a11yToolbarZoomIn, systemImage: "plus.magnifyingglass")
                    .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.magnifyingGlass)
            }
            .photosToolbarButtonControl()
            .accessibilityIdentifier("libraryToolbarZoomIn")
            .accessibilityLabel(Copy.Accessibility.a11yToolbarZoomIn)
            .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
            .help(Copy.Accessibility.a11yToolbarZoomIn)
            }
        }
    }
}
