//
//  PhotoListRowComponents.swift
//  ImageGallery
//
//  Row-level AppKit/SwiftUI components used by PhotoListView: colour label
//  button, context menu helper and the thumbnail cell that registers its
//  screen rect for shared transitions.
//

import AppKit
import SwiftUI

/// Uses an AppKit menu so selection is prepared before the menu opens.
/// Uses an AppKit menu so selection is prepared before the menu opens.
struct ListColorLabelButton: NSViewRepresentable {
    let photo: Photo
    let actions: NativePhotoContextMenuActions
    let borderColor: NSColor

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(frame: NSRect(x: 0, y: 0, width: 24, height: 24))
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.target = context.coordinator
        button.action = #selector(Coordinator.openMenu(_:))
        return button
    }
    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.photo = photo
        context.coordinator.actions = actions
        button.image = PhotoColorLabelPresentation.swatch(
            for: photo.colorLabel,
            dimension: 14,
            border: borderColor,
            borderWidth: 1.5,
            showsEmptyFill: false
        )
        button.setAccessibilityLabel(String(localized: "colorLabel", defaultValue: "色标"))
        button.toolTip = actions.scope(for: photo)?.selectionLabel
        button.setAccessibilityHelp(button.toolTip)
        button.setAccessibilityValue(PhotoColorLabelPresentation.name(for: photo.colorLabel))
        button.setAccessibilityIdentifier("listPhotoColorLabel-\(photo.id.uuidString)")
    }
    final class Coordinator: NSObject {
        var photo: Photo?
        var actions: NativePhotoContextMenuActions?
        @objc func openMenu(_ button: NSButton) {
            guard let photo, let actions else { return }
            actions.prepareSelection(photo)
            let menu = PhotoColorLabelMenu.makeMenu(
                selection: actions.commonSelectionColorLabel(),
                target: self,
                action: #selector(selectColor(_:))
            )
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY), in: button)
        }
        @objc private func selectColor(_ item: NSMenuItem) {
            guard let actions else { return }
            let selected = item.representedObject as? String
            actions.setSelectionColorLabel(item.state == .on ? nil : selected)
        }
    }
}

extension View {
    func photoContextMenu(
        _ photo: Photo,
        actions: NativePhotoContextMenuActions,
        alignment: Alignment = .leading,
        onOpen: @escaping (Photo) -> Void
    ) -> some View {
        frame(maxWidth: .infinity, alignment: alignment)
        .contentShape(Rectangle())
        .contextMenu {
            PhotoContextMenu(photo: photo, actions: actions, onOpen: onOpen)
        }
    }
}

struct PhotoTableThumbnail: View {
    let photo: Photo

    /// 列表没有可查询的可见行，缩略图自己把位置和位图登记上来，
    /// 转场的两端都用这一份，反向才落得回原处。
    @Environment(PhotoListTransitionSources.self) private var transitionSources: PhotoListTransitionSources?
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?
    @State private var lastScreenRect: CGRect = .zero

    private struct Source: Hashable {
        let photoID: UUID
        let url: URL
    }
    private var source: Source { Source(photoID: photo.id, url: photo.fileURL) }

    @State private var image: NSImage?
    @State private var renderedSource: Source?

    var body: some View {
        ZStack {
            if let displayedImage {
                Image(nsImage: displayedImage)
                .resizable()
                .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: Radius.thumb, style: .continuous)
                    .fill(Surface.thumbnailPlaceholder)
                    .overlay {
                        Image(systemName: mediaSymbol)
                            .foregroundStyle(Surface.textSecondary)
                            .font(Typography.caption)
                    }
            }
        }
        // Keep the row mounted so the current screen rect stays registered.
        .opacity(transition?.coveredPaperID == photo.id ? 0 : 1)
        .frame(width: LayoutMetrics.tableThumbnail, height: LayoutMetrics.tableThumbnail)
        .clipShape(RoundedRectangle(cornerRadius: Radius.thumb, style: .continuous))
        .background {
            ScreenRectReader { rect in
                lastScreenRect = rect
                publishTransitionSource()
            }
        }
        .accessibilityHidden(true)
        .onChange(of: displayedImage) { _, _ in
            // 位图晚于布局到位时，位置已经有了，图还是占位符：补报一次。
            publishTransitionSource()
        }
        .onDisappear {
            // 行滚走或视图重建：过期矩形必须作废，否则关闭时会飞向
            // 一个已经不显示这张照片的格子。
            transitionSources?.remove(photo.id)
        }
        .task(id: source) { await loadThumbnail() }
    }

    /// Resolves the row thumbnail for the current source. The `.task` body is a
    /// one-line entry point so the builder modifiers stay under the lint limit.
    private func loadThumbnail() async {
        let requestedSource = source
        let maxPixelSize = LayoutMetrics.tableThumbnail * 2
        let kind = LibraryMediaKind.candidate(for: requestedSource.url)
        if kind == .webLink {
            renderedSource = requestedSource
            image = MediaFileValidator.webLinkCoverData(at: requestedSource.url).flatMap(NSImage.init(data:))
            return
        }
        if kind == .video {
            renderedSource = requestedSource
            image = nil
            let frame = await VideoThumbnailGenerator.image(at: requestedSource.url, maxPixelSize: maxPixelSize)
            guard !Task.isCancelled, renderedSource == requestedSource, source == requestedSource else { return }
            image = frame
            return
        }
        if kind == .document {
            renderedSource = requestedSource
            // A grid cover is already typeset. Keep those same pixels for
            // the row and its flight instead of rendering a smaller copy.
            image = cachedDocumentCover(for: requestedSource.url)
            if image != nil { return }
            let thumbnail = await DocumentThumbnailGenerator.image(
                at: requestedSource.url,
                maxPixelSize: maxPixelSize
            )
            guard !Task.isCancelled, renderedSource == requestedSource, source == requestedSource else { return }
            image = thumbnail
            return
        }
        if kind != .image {
            renderedSource = requestedSource
            image = nil
            return
        }
        let preview = ThumbnailCache.shared.bestAvailablePreview(
            url: requestedSource.url,
            targetPixelSize: maxPixelSize
        )
        renderedSource = requestedSource
        image = preview
        let exactImage = await ImageLoader.loadImageAsync(
            at: requestedSource.url,
            maxPixelSize: maxPixelSize
        )
        guard !Task.isCancelled, renderedSource == requestedSource, source == requestedSource else { return }
        if let exactImage { image = exactImage }
    }

    private var mediaSymbol: String {
        switch LibraryMediaKind.candidate(for: photo.fileURL) {
        case .video: return "film"
        case .audio: return "waveform"
        case .document: return "doc.text"
        case .webLink: return "globe"
        default: return IconNames.photo
        }
    }

    private func publishTransitionSource() {
        // 文档也要登记：列表缩略图已经是页面形状的位图，飞行期间由它
        // 承载画面，落到查看器的实时纸张上才不会硬切。
        let kind = LibraryMediaKind.candidate(for: photo.fileURL)
        guard kind == .image || kind == .document,
              let transitionSources,
              let image = displayedImage,
              lastScreenRect.width >= 1,
              lastScreenRect.height >= 1
        else { return }
        transitionSources.update(
            PhotoViewerTransitionSource(
                photoID: photo.id,
                image: image,
                screenRect: lastScreenRect,
                cornerRadius: Radius.thumb,
                fillsFrame: true
            ), url: kind == .image ? photo.fileURL : nil
        )
    }

    private func cachedDocumentCover(for url: URL) -> NSImage? {
        ThumbnailCache.shared.bestAvailablePreview(url: url, targetPixelSize: ThumbnailPixelTiers.medium)
    }

    /// A Table host may recycle this SwiftUI view before its next `.task`
    /// begins. Never render the previous row's state during that gap: show a
    /// matching cached rendition immediately, or the neutral placeholder.
    private var displayedImage: NSImage? {
        guard renderedSource == source else {
            if LibraryMediaKind.candidate(for: photo.fileURL) == .document {
                return cachedDocumentCover(for: photo.fileURL)
            }
            return ThumbnailCache.shared.bestAvailablePreview(
                url: photo.fileURL,
                targetPixelSize: LayoutMetrics.tableThumbnail * 2
            )
        }
        return image
    }
}
