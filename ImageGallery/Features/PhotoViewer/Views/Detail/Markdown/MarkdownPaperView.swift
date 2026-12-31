//
//  MarkdownPaperView.swift
//  ImageGallery
//
//  The Markdown reading page in the document viewer. Content is parsed off the
//  main actor and replayed as blocks on the shared paper card, so a Markdown
//  file reads like a document page instead of Quick Look's canvas sheet.
//

import SwiftUI

/// Keep geometry out of SwiftUI observation. Only realized blocks report
/// positions; returning from the middle never lays out the preceding text.
@MainActor
final class MarkdownViewport {
    struct Metrics: Equatable {
        let offset: CGFloat
        let maximum: CGFloat
    }

    var scrollOffset: CGFloat = 0
    var maximumOffset: CGFloat = 0
    var horizontalOffsets: [Int: CGFloat] = [:]
    var frames: [Int: CGRect] = [:]

    // Align the same fractional point in both the tall block and viewport.
    // A block ID alone would reopen a many-screen code fence at line one.
    static func anchor(for frame: CGRect, height: CGFloat) -> CGFloat {
        guard height > 0, frame.height > height, frame.minY < 0 else { return 0 }
        return min(1, -frame.minY / (frame.height - height))
    }

    struct ZoomAnchor: Equatable {
        let index: Int
        let fraction: CGFloat
    }

    // The same fractional point in a row and the viewport stays aligned
    // through reflow. This also works inside a many-screen code fence.
    func zoomAnchor(height: CGFloat) -> ZoomAnchor? {
        guard height > 1, scrollOffset > 1 else { return nil }
        let center = height / 2
        let visible = frames.filter { $0.value.maxY > 0 && $0.value.minY < height }
        guard let row = visible.min(by: { lhs, rhs in
            let a = max(0, lhs.value.minY - center, center - lhs.value.maxY)
            let b = max(0, rhs.value.minY - center, center - rhs.value.maxY)
            return a == b ? lhs.key < rhs.key : a < b
        }) else { return nil }
        let space = height - row.value.height
        let fraction = abs(space) < 1 ? 0.5 : min(1, max(0, row.value.minY / space))
        return ZoomAnchor(index: row.key, fraction: fraction)
    }

    func firstVisible(height: CGFloat) -> (index: Int, offset: CGFloat) {
        let first = frames.filter { $0.value.maxY > 0 && $0.value.minY < height }
            .min { $0.key < $1.key }
        guard let first else { return (0, 0) }
        return (first.key, MarkdownPaperLayout.insets.top - first.value.minY)
    }
}

struct MarkdownPaperView: View {
    let url: URL
    var photoID: UUID? = nil
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?
    @Environment(DocumentReadingSession.self) private var session: DocumentReadingSession?
    @Environment(\.displayScale) private var displayScale
    @State private var position = ScrollPosition(idType: Int.self)
    @State private var zoom: CGFloat = 1
    @State private var pinchStart: CGFloat?
    @State private var pinchAnchor: MarkdownViewport.ZoomAnchor?
    @State private var entry: MarkdownDocumentStore.Entry?
    @State private var viewport = MarkdownViewport()
    @State private var didFail = false

    var body: some View {
        DocumentPaperPage(aspect: DocumentPageMetrics.portraitAspect, photoID: nil, readingLayout: true) {
            paper
        }
        .task(id: url) {
            await load()
        }
    }

    @ViewBuilder
    private var paper: some View {
        if let entry, !entry.document.blocks.isEmpty {
            let displayedDocument = entry.document
            GeometryReader { proxy in
                let paperSize = proxy.size
                let scale = max(0.94, proxy.size.width / MarkdownPaperLayout.pageWidth) * zoom
                let width = proxy.size.width / scale
                let height = proxy.size.height / scale
                let inset = min(MarkdownPaperLayout.insets.leading, max(20, (width - MarkdownPaperLayout.textWidth) / 2))
                let column = max(1, width - 2 * inset)
                ScrollView(.vertical) {
                    MarkdownBlocksView(document: displayedDocument, viewport: viewport, columnWidth: column)
                        // Legacy scrollbars reserve space. Take that space out of
                        // the trailing margin, never out of the text column.
                        .frame(width: column, alignment: .leading)
                        .padding(.leading, inset)
                        .padding(.top, MarkdownPaperLayout.insets.top)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .scrollPosition($position, anchor: .top)
                .onAppear {
                    guard case let .markdown(saved) = session?.bookmark(for: url) else { return }
                    if saved.anchor > 0, abs(width - saved.width) >= 1 {
                        position.scrollTo(id: saved.block, anchor: UnitPoint(x: 0, y: saved.anchor))
                    } else if saved.anchor == 0, saved.block > 0 {
                        position.scrollTo(id: saved.block, anchor: .top)
                    }
                }
                .onChange(of: position.viewID(type: Int.self)) { rememberPosition(width: width, height: height) }
                .onChange(of: zoom) { rememberPosition(width: width, height: height) }
                .onScrollGeometryChange(for: MarkdownViewport.Metrics.self) {
                    MarkdownViewport.Metrics(offset: max(0, $0.contentOffset.y), maximum: max(0, $0.contentSize.height - $0.containerSize.height))
                } action: { _, geometry in
                    viewport.scrollOffset = geometry.offset
                    viewport.maximumOffset = geometry.maximum
                    if displayedDocument.blocks.count == 1 || viewport.frames.values.contains(where: { $0.height > height && $0.minY <= 0 && $0.maxY > 0 }) {
                        rememberPosition(width: width, height: height)
                    }
                }
                .onChange(of: session?.request?.id) {
                    guard let request = session?.request, request.url == url else { return }
                    switch request.action {
                    case .larger: setZoom(zoom + 0.1, anchor: viewport.zoomAnchor(height: height))
                    case .smaller: setZoom(zoom - 0.1, anchor: viewport.zoomAnchor(height: height))
                    case .fit: setZoom(1, anchor: viewport.zoomAnchor(height: height))
                    case .scroll(let move):
                        let offset = move.offset(from: viewport.scrollOffset, height: height, maximum: viewport.maximumOffset)
                        if offset == 0 { position.scrollTo(edge: .top) }
                        else if offset == viewport.maximumOffset {
                            position.scrollTo(id: displayedDocument.blocks.count - 1, anchor: .bottom)
                        }
                        else { position.scrollTo(y: offset) }
                    }
                }
                .simultaneousGesture(MagnifyGesture().onChanged { value in
                    if pinchStart == nil {
                        pinchStart = zoom
                        pinchAnchor = viewport.zoomAnchor(height: height)
                    }
                    setZoom((pinchStart ?? zoom) * value.magnification, anchor: pinchAnchor)
                }.onEnded { _ in
                    pinchStart = nil
                    pinchAnchor = nil
                })
                .environment(\.openURL, OpenURLAction { target in
                    if target.relativeString.hasPrefix("#"), let fragment = target.fragment?.removingPercentEncoding,
                       let index = displayedDocument.headingIndex(for: fragment) {
                        position.scrollTo(id: index, anchor: .top)
                        return .handled
                    }
                    return MarkdownLink.canOpen(target) ? .systemAction : .discarded
                })
                .coordinateSpace(name: "markdown-viewport")
                .frame(width: width, height: height)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .overlay {
                    if let photoID {
                        DocumentViewerTransitionDestination(photoID: photoID, contentScale: scale * displayScale, clipsPage: true, snapshot: { [viewport] in
                            guard width > 0, height > 0 else { return nil }
                            let first = viewport.firstVisible(height: height)
                            let page = MarkdownThumbnailPage(document: displayedDocument, firstBlock: first.index,
                                offset: first.offset, height: height, columnWidth: column, leading: inset, snapshot: viewport)
                                .environment(\.colorScheme, .light)
                            let renderer = ImageRenderer(content: page)
                            // Match the window's backing pixels at the start of the
                            // return. Keep the logical viewport independent of zoom.
                            renderer.scale = min(scale * displayScale, 2048 / max(width, height))
                            renderer.isOpaque = true
                            guard let bitmap = renderer.cgImage else { return nil }
                            return NSImage(cgImage: bitmap, size: paperSize)
                        })
                    }
                }
            }
        } else if didFail || entry != nil {
            VStack(spacing: Spacing.sm) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(Typography.largeTitle)
                    .foregroundStyle(Surface.textTertiary)
                Text(didFail ? Copy.Detail.detailLoadFailed : Copy.Detail.emptyDocument)
                    .font(Typography.body)
                    .foregroundStyle(Surface.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(Spacing.xxl)
            .onAppear {
                if let photoID { transition?.markDestinationLoadFailed(photoID: photoID) }
            }
        } else {
            DeferredPreviewIndicator { ProgressView().controlSize(.small) }
        }
    }

    private func setZoom(_ value: CGFloat, anchor: MarkdownViewport.ZoomAnchor?) {
        let next = min(1.8, max(0.8, value))
        guard next != zoom else { return }
        zoom = next
        if let anchor {
            position.scrollTo(id: anchor.index, anchor: UnitPoint(x: 0, y: anchor.fraction))
        } else if viewport.scrollOffset <= 1 {
            position.scrollTo(edge: .top)
        }
    }

    private func rememberPosition(width: CGFloat, height: CGFloat) {
        guard let entry else { return }
        let block = position.viewID(type: Int.self) ?? viewport.firstVisible(height: height).index
        let anchor = MarkdownViewport.anchor(for: viewport.frames[block] ?? .zero, height: height)
        let atStart = block == 0 && anchor == 0 && viewport.scrollOffset < 1 && abs(zoom - 1) < 0.001
        let location = DocumentReadingSession.TextLocation(block: block, zoom: zoom,
                                                          revision: entry.revision, anchor: anchor,
                                                          offset: viewport.scrollOffset, width: width)
        session?.remember(atStart ? nil : .markdown(location), for: url)
    }

    private func load() async {
        let loaded = await MarkdownDocumentStore.shared.entry(for: url)
        guard !Task.isCancelled else { return }
        if case let .markdown(saved) = session?.bookmark(for: url) {
            if let loaded, loaded.revision == saved.revision, loaded.document.blocks.indices.contains(saved.block) {
                zoom = saved.zoom
                if saved.anchor > 0 || loaded.document.blocks.count == 1 {
                    // ScrollPosition measures from the target stack, while
                    // ScrollGeometry includes the paper margin above it.
                    let y = saved.offset - MarkdownPaperLayout.insets.top
                    if y > 0 { position = ScrollPosition(y: y) }
                }
            } else {
                session?.remember(nil, for: url)
            }
        }
        entry = loaded
        didFail = loaded == nil
    }
}

enum MarkdownLink {
    static func canOpen(_ url: URL) -> Bool {
        switch url.scheme?.lowercased() {
        case "https", "http": url.host?.isEmpty == false
        case "mailto": !url.path.isEmpty
        default: false
        }
    }
}

extension MarkdownDocument {
    func headingIndex(for fragment: String) -> Int? {
        guard !fragment.isEmpty else { return nil }
        return blocks.firstIndex { block in
            guard case let .heading(_, title) = block else { return false }
            let slug = String(title.characters).lowercased().split(whereSeparator: \.isWhitespace).joined(separator: "-")
            return slug == fragment.lowercased()
        }
    }
}
