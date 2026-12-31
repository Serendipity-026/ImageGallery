import SwiftUI

/// The folder owns the ordered file URLs. This viewer only owns the active
/// renderer, so navigation never loads the directory into SwiftData.
struct DiskAssetViewer: View {
    let item: DiskItem
    let index: Int
    let count: Int
    let move: (Int) -> Void
    let close: () -> Void
    @State private var reading = DocumentReadingSession()
    @State private var toggle = 0
    @State private var sound = PlaybackSoundSettings()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            DiskAssetCanvas(item: item, toggle: toggle)
                .id(item)
                .environment(reading)
                .environment(sound)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("diskViewer-" + item.name)
        .contextMenu {
            Button(Copy.Library.diskViewerBackToFolder, action: close)
            Button(Copy.Library.diskViewerPreviousItem) { move(-1) }.disabled(index == 0)
            Button(Copy.Library.diskViewerNextItem) { move(1) }.disabled(index + 1 >= count)
            Divider()
            Button(Copy.Navigation.revealInFinder) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        }
        .background(Surface.contentCanvas)
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true }
        .onKeyPress(.space) {
            if item.kind == .audio || item.kind == .video {
                toggle += 1
            } else if DocumentReadingSession.supports(item.url) {
                reading.request = .init(url: item.url, action: .scroll(.pageDown))
            } else { return .ignored }
            return .handled
        }
        .onKeyPress(.escape) { close(); return .handled }
        .onKeyPress(.leftArrow) { move(-1); return .handled }
        .onKeyPress(.rightArrow) { move(1); return .handled }
    }
}

private struct DiskAssetCanvas: View {
    let item: DiskItem
    @State private var playbackID = UUID()
    @State private var playbackFocus = PlaybackButtonFocusState()
    let toggle: Int
    @State private var page: PDFPagePosition?
    @Environment(DocumentReadingSession.self) private var reading

    var body: some View {
        switch item.kind {
        case .image:
            DiskImageCanvas(item: item)
        case .audio, .video:
            MediaPlaybackCanvas(url: item.url, title: item.name, photoID: playbackID,
                                focusState: playbackFocus, isVideo: item.kind == .video,
                                toggleRequest: toggle, bottomInset: 16,
                                onFileInfoChanged: { _ in },
                                onButtonFocusChanged: { playbackFocus.activate = $0 })

        case .document:
            if DocumentReadingSession.supports(item.url) {
                VStack(spacing: 0) {
                    if item.url.pathExtension.lowercased() == "pdf" {
                        PDFDocumentCanvas(url: item.url) { page = $0 }
                    } else {
                        MarkdownPaperView(url: item.url)
                    }
                    HStack {
                        if let page, page.isKnown {
                            Text("\(page.currentPageNumber) / \(page.pageCount)").monospacedDigit()
                        }
                        DiskZoomControls { reading.request = .init(url: item.url, action: $0) }
                    }.padding(.bottom, Spacing.md)
                }
            } else {
                DocumentCanvas(url: item.url)
            }
        case .webLink, nil:
            VStack(spacing: 0) {
                DocumentPreviewView(url: item.url)
                HStack {
                    Text(verbatim: item.format)
                    if let size = item.size {
                        Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                    }
                }.foregroundStyle(Surface.textSecondary).padding(Spacing.md)
            }
        }
    }
}

private struct DiskZoomControls: View {
    let zoom: (DocumentReadingSession.Action) -> Void

    var body: some View {
        HStack {
            Button { zoom(.smaller) } label: { Label(Copy.Accessibility.zoomPopoverZoomOut, systemImage: "minus.magnifyingglass") }
            Button { zoom(.fit) } label: { Label(Copy.Library.diskViewerZoomToFit, systemImage: "arrow.down.right.and.arrow.up.left") }
            Button { zoom(.larger) } label: { Label(Copy.Accessibility.zoomPopoverZoomIn, systemImage: "plus.magnifyingglass") }
        }.labelStyle(.iconOnly)
    }
}

private struct DiskImageCanvas: View {
    let item: DiskItem
    @State private var model: PhotoDetailViewModel?

    var body: some View {
        VStack(spacing: 0) {
            if let model {
                ZoomablePhotoView(viewModel: model, onRetry: { model.retryImageLoad() })
                DiskZoomControls { action in
                    switch action {
                    case .larger: model.zoomIn()
                    case .smaller: model.zoomOut()
                    case .fit: model.resetZoom()
                    case .scroll: break
                    }
                }.padding(.bottom, Spacing.md)
            }
        }
        .onAppear {
            guard model == nil else { return }
            // Transient adapter for the existing zoom and decode pipeline.
            let photo = Photo(filename: item.name, fileURL: item.url, fileSize: Int64(item.size ?? 0),
                              width: 0, height: 0)
            model = PhotoDetailViewModel(photos: [photo])
        }
    }
}
