import AppKit
import SwiftUI

struct PhotosLibraryGrid: View {
    private static var scrollerGutter: CGFloat {
        NSScroller.preferredScrollerStyle == .overlay ? 0 : 18
    }

    let photos: [Photo]
    @Binding var selection: SelectionState
    let thumbnailSize: Double
    let spacing: Double
    let cornerRadius: Double
    let useAsyncThumbnails: Bool
    @Binding var isDropTargeted: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void
    let onDelete: (Photo) -> Void
    let onRevealInFinder: (Photo) -> Void

    var body: some View {
        GeometryReader { proxy in
            let metrics = gridMetrics(width: proxy.size.width)
            PersistentScrollbarScrollView {
                LazyVGrid(columns: metrics.columns, alignment: .leading, spacing: metrics.spacing) {
                    ForEach(photos) { photo in
                        PhotosThumbnailCell(
                            photo: photo,
                            size: metrics.cellSize,
                            cornerRadius: CGFloat(cornerRadius),
                            selected: selection.contains(photo.id),
                            useAsyncThumbnail: useAsyncThumbnails,
                            onDelete: { onDelete(photo) },
                            onRevealInFinder: { onRevealInFinder(photo) }
                        )
                        .id(photo.id)
                        .gesture(
                            TapGesture(count: 2)
                                .exclusively(before: TapGesture(count: 1))
                                .onEnded { value in
                                    switch value {
                                    case .first:
                                        onDoubleTap(photo)
                                    case .second:
                                        onTap(photo)
                                    }
                                }
                        )
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 16 + Self.scrollerGutter)
                .padding(.vertical, 14)
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .overlay {
                if photos.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 42))
                            .foregroundStyle(.tertiary)
                        Text("没有照片")
                            .font(.title3.weight(.semibold))
                        Text("拖入图片或调整筛选条件")
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            onDrop(urls.map { NSItemProvider(object: $0 as NSURL) })
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .animation(nil, value: photos.map(\.id))
        .animation(nil, value: selection.selectedIDs)
    }

    private func gridMetrics(width: CGFloat) -> (columns: [GridItem], cellSize: CGFloat, spacing: CGFloat) {
        let sidePadding: CGFloat = 32 + Self.scrollerGutter
        let availableWidth = max(120, width - sidePadding)
        let targetSize = CGFloat(max(96, min(360, thumbnailSize)))
        let gap = CGFloat(max(2, min(18, spacing)))
        let count = max(1, Int((availableWidth + gap) / (targetSize + gap)))
        let cellSize = floor((availableWidth - CGFloat(count - 1) * gap) / CGFloat(count))
        let columns = Array(repeating: GridItem(.fixed(cellSize), spacing: gap, alignment: .top), count: count)
        return (columns, cellSize, gap)
    }
}
