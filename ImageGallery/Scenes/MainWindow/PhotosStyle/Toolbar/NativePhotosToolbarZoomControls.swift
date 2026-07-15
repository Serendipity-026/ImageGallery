import SwiftUI

struct NativePhotosToolbarZoomControls: View {
    @Binding var thumbnailSize: Double

    var body: some View {
        ControlGroup {
            Button {
                if let smaller = ThumbnailDensity.smaller(than: thumbnailSize) {
                    thumbnailSize = smaller.size
                }
            } label: {
                Label("缩小缩略图", systemImage: "minus.magnifyingglass")
            }
            .photosToolbarIconControl()
            .tint(.primary)
            .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)
            .help("缩小缩略图")

            Button {
                if let larger = ThumbnailDensity.larger(than: thumbnailSize) {
                    thumbnailSize = larger.size
                }
            } label: {
                Label("放大缩略图", systemImage: "plus.magnifyingglass")
            }
            .photosToolbarIconControl()
            .tint(.primary)
            .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
            .help("放大缩略图")
        }
        .controlSize(.regular)
        .tint(.primary)
        .help("调整缩略图大小")
    }
}
