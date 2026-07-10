import SwiftUI

struct PhotosToolbarZoomControls: View {
    @Binding var thumbnailSize: Double

    var body: some View {
        HStack(spacing: 8) {
            zoomButton(systemName: "minus.magnifyingglass") {
                if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
                    thumbnailSize = prev.size
                }
            }
            .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)

            zoomButton(systemName: "plus.magnifyingglass") {
                if let next = ThumbnailDensity.larger(than: thumbnailSize) {
                    thumbnailSize = next.size
                }
            }
            .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
        }
    }

    private func zoomButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
        }
        .buttonStyle(.borderless)
    }
}
