import AppKit
import SwiftUI

/// Bridges the value used by macOS `Table` to the app's richer selection
/// model. The table owns modifier-key range selection; the app still owns the
/// current item used by the inspector and keyboard commands.
enum PhotoTableSelection {
    static func state(from selectedIDs: Set<UUID>, previous: SelectionState) -> SelectionState {
        guard !selectedIDs.isEmpty else { return .empty }
        if selectedIDs.count == 1, let id = selectedIDs.first {
            return SelectionState(selectedIDs: [id], lastSelectedID: id, selectedPhotoID: id)
        }
        let anchor = previous.lastSelectedID.flatMap { selectedIDs.contains($0) ? $0 : nil }
            ?? selectedIDs.first
        return SelectionState(selectedIDs: selectedIDs, lastSelectedID: anchor, selectedPhotoID: nil)
    }
}

/// Native macOS management view. `Table` provides column headers, keyboard
/// navigation, range selection, and VoiceOver's row/column semantics without
/// recreating those behaviors in a custom scroll view.
struct PhotoListView: View {
    @Binding var selection: SelectionState
    let photos: [Photo]
    let searchText: String
    var metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:]
    @Binding var scrollAnchorPhotoID: UUID?
    var keyboardFocusRestoreID: UUID?
    let contextMenuActions: NativePhotoContextMenuActions
    let onDoubleTap: (Photo) -> Void

    @FocusState private var isTableFocused: Bool
    @State private var hoverWarmupTask: Task<Void, Never>?
    @Environment(PhotoListTransitionSources.self) private var transitionSources: PhotoListTransitionSources?

    var body: some View {
        Table(photos, selection: tableSelection) {
            TableColumn(String(localized: "tableColumnName", defaultValue: "名称")) { photo in
                HStack(spacing: Spacing.sm) {
                    PhotoTableThumbnail(photo: photo)
                    HighlightedText(text: photo.filename, query: searchText)
                        .lineLimit(1)
                        .truncationMode(.middle)

                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { onDoubleTap(photo) }
                .onHover { hovering in
                    hoverWarmupTask?.cancel()
                    guard hovering, LibraryMediaKind.candidate(for: photo.fileURL) == .image else { return }
                    let url = photo.fileURL
                    hoverWarmupTask = Task {
                        try? await Task.sleep(nanoseconds: 600_000_000)
                        guard !Task.isCancelled else { return }
                        _ = await ImageLoader.loadImageAsync(at: url,
                            maxPixelSize: PhotoViewerImageRequest.maxPixelSize, priority: .prefetch)
                    }
                }
                .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
                .accessibilityLabel(
                    Copy.accessibilityPhotoLabel(
                        photo.filename,
                        rating: photo.rating,
                        selected: selection.contains(photo.id)
                    ) + "，" + PhotoColorLabelPresentation.name(for: photo.colorLabel)
                )
                .accessibilityHint(Copy.a11yOpenPhotoHint)
            }
            .width(min: LayoutMetrics.tableNameColumnMin, ideal: LayoutMetrics.tableNameColumnIdeal)

            TableColumn(Copy.tableColumnSize) { photo in
                Text(FileSizeFormatter.format(photo.fileSize))
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(LayoutMetrics.tableSizeColumn)

            TableColumn(String(localized: "tableColumnDate", defaultValue: "日期")) { photo in
                Text(DateFormatters.listDateTime.string(
                    from: metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
                ))
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(LayoutMetrics.tableDateColumn)

            TableColumn(Copy.tableColumnRating) { photo in
                HStack(spacing: 0) {
                    ForEach(1...5, id: \.self) { star in
                        let filled = star <= photo.rating
                        let clearsRating = star == photo.rating
                        Button {
                            contextMenuActions.prepareSelection(photo)
                            contextMenuActions.setSelectionRating(clearsRating ? 0 : star)
                        } label: {
                            Image(systemName: filled ? "star.fill" : "circle.fill")
                                .font(filled ? Typography.tableRatingFilledIcon : Typography.tableRatingEmptyIcon)
                                .foregroundStyle(filled ? Color.primary : Color.secondary)
                                .frame(width: 16, height: 24)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(clearsRating
                            ? String(localized: "photoRatingClearHint", defaultValue: "清除评级")
                            : String(format: String(localized: "photoRatingSetHint", defaultValue: "设为 %ld 星"), star))
                        .accessibilityLabel(clearsRating
                            ? String(format: String(localized: "photoRatingClearLabel", defaultValue: "清除 %@ 的评级"), photo.filename)
                            : String(format: String(localized: "photoRatingSetLabel", defaultValue: "%@ 设为 %ld 星"), photo.filename, star))
                        .accessibilityIdentifier("listPhotoRating-\(photo.id.uuidString)-\(star)")
                    }
                }
                .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(88)

            TableColumn(String(localized: "tableColumnColorLabel", defaultValue: "色标")) { photo in
                ListColorLabelButton(photo: photo, actions: contextMenuActions)
                    .frame(width: 24, height: 24)
                .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(60)

            TableColumn(String(localized: "tableColumnFileType", defaultValue: "文件类型")) { photo in
                Text(photo.fileURL.pathExtension.isEmpty ? "—" : photo.fileURL.pathExtension.uppercased())
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
                    .accessibilityLabel(photo.fileURL.pathExtension.isEmpty
                        ? String(localized: "tableFileTypeUnknown", defaultValue: "未知文件类型")
                        : photo.fileURL.pathExtension.uppercased())
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(88)
        }
        .tableStyle(.inset)
        .scrollPosition(id: $scrollAnchorPhotoID, anchor: .top)
        .focused($isTableFocused)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yPhotoList)
        .accessibilityValue(Copy.a11yGridPhotoCount(photos.count))
        .onKeyPress(keys: [.return]) { keyPress in
            openSelectedPhoto(for: keyPress)
        }
        .task {
            // The view-mode menu can restore the removed grid as responder
            // after Table's synchronous appearance callback. Wait for that
            // transition to finish, then focus the newly mounted surface.
            await Task.yield()
            guard !Task.isCancelled else { return }
            focusTableIfAllowed()
        }
        .onChange(of: keyboardFocusRestoreID) { _, _ in
            restoreKeyboardFocusIfNeeded()
        }
        .onDisappear {
            hoverWarmupTask?.cancel()
            // 整个列表被换掉（切成网格、清空筛选）时，登记的行都已经不在屏幕上了。
            transitionSources?.removeAll()
        }
    }

    private var tableSelection: Binding<Set<UUID>> {
        Binding(
            get: { selection.selectedIDs },
            set: { selectedIDs in
                selection = PhotoTableSelection.state(from: selectedIDs, previous: selection)
            }
        )
    }

    private func openSelectedPhoto(for keyPress: KeyPress) -> KeyPress.Result {
        guard PhotoBrowsingActivationPolicy.shouldOpen(modifiers: keyPress.modifiers) else {
            return .ignored
        }
        guard let id = selection.singleSelectedID,
              let photo = photos.first(where: { $0.id == id })
        else { return .ignored }
        onDoubleTap(photo)
        return .handled
    }

    /// Space deliberately has no binding here: the Quick Look panel is no
    /// longer reachable from the list. Return keeps opening the full viewer.
    private func restoreKeyboardFocusIfNeeded() {
        guard let keyboardFocusRestoreID,
              keyboardFocusRestoreID == selection.singleSelectedID else { return }
        focusTableIfAllowed()
    }

    private func focusTableIfAllowed() {
        // Never take input back from another window, an editor or a panel
        // that appeared while the deferred mount request was waiting.
        guard let window = NSApp.keyWindow,
              window.identifier == MainWindowScenePolicy.windowIdentifier,
              window.attachedSheet == nil,
              NSApp.modalWindow == nil,
              !MainWindowKeyboardFocusPolicy.isTextInputResponder(window.firstResponder) else { return }
        isTableFocused = true
    }
}

/// Uses an AppKit menu so selection is prepared before the menu opens.
private struct ListColorLabelButton: NSViewRepresentable {
    let photo: Photo
    let actions: NativePhotoContextMenuActions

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
        button.image = PhotoColorLabelPresentation.swatch(for: photo.colorLabel)
        button.setAccessibilityLabel(String(localized: "colorLabel", defaultValue: "色标"))
        button.setAccessibilityValue(PhotoColorLabelPresentation.name(for: photo.colorLabel))
        button.setAccessibilityIdentifier("listPhotoColorLabel-\(photo.id.uuidString)")
    }
    final class Coordinator: NSObject {
        var photo: Photo?
        var actions: NativePhotoContextMenuActions?
        @objc func openMenu(_ button: NSButton) {
            guard let photo, let actions else { return }
            actions.prepareSelection(photo)
            let menu = NSMenu()
            let options: [(String?, String)] = [(nil, PhotoColorLabelPresentation.name(for: nil))]
                + PhotoColorLabelPresentation.colors.map { (Optional($0.0), $0.1) }
            for (value, title) in options {
                let item = NSMenuItem(title: title, action: #selector(selectColor(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = value
                item.state = photo.colorLabel == value ? .on : .off
                let attachment = NSTextAttachment()
                attachment.image = PhotoColorLabelPresentation.swatch(for: value)
                attachment.bounds = NSRect(x: 0, y: -1, width: 12, height: 12)
                let label = NSMutableAttributedString(attachment: attachment)
                label.append(NSAttributedString(string: "  " + title))
                item.attributedTitle = label
                menu.addItem(item)
            }
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY), in: button)
        }
        @objc private func selectColor(_ item: NSMenuItem) {
            guard let photo, let actions else { return }
            let selected = item.representedObject as? String
            actions.setSelectionColorLabel(selected == photo.colorLabel ? nil : selected)
        }
    }
}

private extension View {
    func photoContextMenu(
        _ photo: Photo,
        actions: NativePhotoContextMenuActions,
        onOpen: @escaping (Photo) -> Void
    ) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .contextMenu {
            PhotoContextMenu(photo: photo, actions: actions, onOpen: onOpen)
        }
    }
}

private struct PhotoTableThumbnail: View {
    let photo: Photo

    /// 列表没有可查询的可见行，缩略图自己把位置和位图登记上来，
    /// 转场的两端都用这一份，反向才落得回原处。
    @Environment(PhotoListTransitionSources.self) private var transitionSources: PhotoListTransitionSources?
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
        if kind == .video {
            renderedSource = requestedSource
            image = nil
            let frame = await VideoThumbnailGenerator.image(at: requestedSource.url, maxPixelSize: maxPixelSize)
            guard !Task.isCancelled, renderedSource == requestedSource, source == requestedSource else { return }
            image = frame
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
        default: return IconNames.photo
        }
    }

    private func publishTransitionSource() {
        guard LibraryMediaKind.candidate(for: photo.fileURL) == .image,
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
            ), url: photo.fileURL
        )
    }

    /// A Table host may recycle this SwiftUI view before its next `.task`
    /// begins. Never render the previous row's state during that gap: show a
    /// matching cached rendition immediately, or the neutral placeholder.
    private var displayedImage: NSImage? {
        guard renderedSource == source else {
            return ThumbnailCache.shared.bestAvailablePreview(
                url: photo.fileURL,
                targetPixelSize: LayoutMetrics.tableThumbnail * 2
            )
        }
        return image
    }
}
