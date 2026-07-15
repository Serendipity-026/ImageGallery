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
    let showFilename: Bool
    let showRatingBadge: Bool
    let thumbnailCacheQuality: ThumbnailCacheQuality
    let thumbnailRefreshTokens: [UUID: UInt]
    let thumbnailRefreshRevision: UInt
    let visiblePhotosRevision: UInt
    let unavailablePhotoIDs: Set<UUID>
    @Binding var isDropTargeted: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void
    let onDelete: (Photo) -> Void
    let onRevealInFinder: (Photo) -> Void
    let onRelink: (Photo) -> Void
    @State private var thumbnailPrefetcher = ThumbnailVisibleRegionPrefetcher()
    @State private var marqueeRect: CGRect?
    @State private var isMarqueeSelecting = false
    @FocusState private var isGridFocused: Bool

    var body: some View {
        GeometryReader { proxy in
            let metrics = gridMetrics(width: proxy.size.width)
            PersistentScrollbarScrollView(
                contentIdentity: GridContentIdentity(
                    photoRevision: visiblePhotosRevision,
                    thumbnailRefreshRevision: thumbnailRefreshRevision,
                    layout: GridLayoutReloadKey(
                        columnCount: metrics.columns.count,
                        cellSize: metrics.cellSize
                    ),
                    selection: selection.selectedIDs,
                    thumbnailSize: thumbnailSize,
                    spacing: spacing,
                    cornerRadius: cornerRadius,
                    showFilename: showFilename,
                    showRatingBadge: showRatingBadge,
                    quality: thumbnailCacheQuality
                ),
                onVisibleRectChange: { rect in
                    thumbnailPrefetcher.visibleRectDidChange(rect)
                }
            ) {
                LazyVGrid(columns: metrics.columns, alignment: .leading, spacing: metrics.spacing) {
                    ForEach(photos) { photo in
                        PhotosThumbnailCell(
                            photo: photo,
                            size: metrics.cellSize,
                            cornerRadius: CGFloat(cornerRadius),
                            selected: selection.contains(photo.id),
                            showFilename: showFilename,
                            showRatingBadge: showRatingBadge,
                            thumbnailCacheQuality: thumbnailCacheQuality,
                            thumbnailRefreshToken: thumbnailRefreshTokens[photo.id, default: 0],
                            isUnavailable: unavailablePhotoIDs.contains(photo.id),
                            onDelete: { onDelete(photo) },
                            onRevealInFinder: { onRevealInFinder(photo) },
                            onRelink: { onRelink(photo) }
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
                .overlay(alignment: .topLeading) {
                    if let marqueeRect {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Color.accentColor.opacity(0.14))
                            .overlay {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .stroke(Color.accentColor, lineWidth: 1)
                            }
                            .frame(width: marqueeRect.width, height: marqueeRect.height)
                            .offset(x: marqueeRect.minX, y: marqueeRect.minY)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
                .simultaneousGesture(
                    TapGesture().onEnded { isGridFocused = true }
                )
                .simultaneousGesture(marqueeGesture(metrics: metrics))
                .padding(.leading, 16)
                .padding(.trailing, 16 + Self.scrollerGutter)
                .padding(.vertical, 14)
            }
            .task(id: ThumbnailPrefetchConfiguration(
                photoRevision: visiblePhotosRevision,
                layout: GridLayoutReloadKey(
                    columnCount: metrics.columns.count,
                    cellSize: metrics.cellSize
                ),
                spacing: metrics.spacing,
                showsFilename: showFilename,
                maxPixelSize: ThumbnailRenderConfiguration.cachePixelSize(quality: thumbnailCacheQuality)
            )) {
                thumbnailPrefetcher.configure(
                    region: ThumbnailVisibleRegion(
                        itemCount: photos.count,
                        columns: metrics.columns.count,
                        rowHeight: metrics.cellSize + metrics.spacing + (showFilename ? 21 : 0),
                        contentTopInset: 14
                    ),
                    photos: photos,
                    photoRevision: visiblePhotosRevision,
                    maxPixelSize: ThumbnailRenderConfiguration.cachePixelSize(quality: thumbnailCacheQuality)
                )
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .overlay {
                if photos.isEmpty {
                    VStack(spacing: Spacing.md) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: LayoutMetrics.gridEmptyStateIcon))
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
        .focusable()
        .focused($isGridFocused)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yGridLabel)
        .accessibilityValue(Copy.a11yGridPhotoCount(photos.count))
        .transaction { $0.animation = nil }
        .animation(nil, value: visiblePhotosRevision)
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

    private func marqueeGesture(
        metrics: (columns: [GridItem], cellSize: CGFloat, spacing: CGFloat)
    ) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                if !isMarqueeSelecting {
                    guard NSEvent.modifierFlags.contains(.option) else { return }
                    isMarqueeSelecting = true
                }
                marqueeRect = marqueeRect(from: value.startLocation, to: value.location)
            }
            .onEnded { value in
                defer {
                    marqueeRect = nil
                    isMarqueeSelecting = false
                }
                guard isMarqueeSelecting else { return }

                let selectedIDs = GridMarqueeSelection.selectedIDs(
                    itemIDs: photos.map(\.id),
                    rectangle: marqueeRect(from: value.startLocation, to: value.location),
                    columnCount: metrics.columns.count,
                    cellSize: metrics.cellSize,
                    spacing: metrics.spacing,
                    showsFilename: showFilename
                )
                selection = SelectionState(
                    selectedIDs: selectedIDs,
                    lastSelectedID: nil,
                    selectedPhotoID: nil
                )
            }
    }

    private func marqueeRect(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }
}

private struct ThumbnailPrefetchConfiguration: Hashable {
    let photoRevision: UInt
    let layout: GridLayoutReloadKey
    let spacing: CGFloat
    let showsFilename: Bool
    let maxPixelSize: CGFloat
}

private struct GridContentIdentity: Hashable {
    let photoRevision: UInt
    let thumbnailRefreshRevision: UInt
    /// The hosted LazyVGrid captures fixed column widths. A bucketed layout
    /// identity updates it during meaningful split-view resizes, without
    /// rebuilding the hosted hierarchy for every animation frame.
    let layout: GridLayoutReloadKey
    /// Cells currently receive the selection flag as a value. Keep this in the
    /// host identity until selection is moved into the hosted view's own
    /// binding-driven state.
    let selection: Set<UUID>
    let thumbnailSize: Double
    let spacing: Double
    let cornerRadius: Double
    let showFilename: Bool
    let showRatingBadge: Bool
    let quality: ThumbnailCacheQuality
}

/// A stable layout identity for the AppKit-hosted grid.
///
/// Sidebar transitions report many intermediate widths. The grid needs a
/// refreshed fixed-column layout eventually, but rebuilding its hosting view
/// for each sub-pixel change cancels visible thumbnail work and causes jank.
struct GridLayoutReloadKey: Hashable {
    private static let cellSizeBucketWidth: CGFloat = 32

    let columnCount: Int
    let cellSizeBucket: Int

    init(columnCount: Int, cellSize: CGFloat) {
        self.columnCount = columnCount
        cellSizeBucket = Int(cellSize / Self.cellSizeBucketWidth)
    }
}
