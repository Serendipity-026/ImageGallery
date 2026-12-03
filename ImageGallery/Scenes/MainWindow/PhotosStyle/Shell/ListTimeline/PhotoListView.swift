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
    /// 窗口失焦时 AppKit 把 Table 的选中底换成浅灰；此时白字会消失，需要退回墨色。
    @Environment(\.controlActiveState) private var controlActiveState
    @State private var hoverWarmupTask: Task<Void, Never>?
    @State private var hoveredPhotoID: UUID?
    @State private var hoverClearTask: Task<Void, Never>?
    @Environment(PhotoListTransitionSources.self) private var transitionSources: PhotoListTransitionSources?

    var body: some View {
        Table(photos, selection: tableSelection) {
            TableColumn(String(localized: "tableColumnName", defaultValue: "名称")) { photo in
                HStack(spacing: Spacing.sm) {
                    PhotoTableThumbnail(photo: photo)
                    HighlightedText(text: photo.filename, query: searchText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(selectionForeground(photo) ?? Surface.textPrimary)
                        .help(photo.filename)

                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { onDoubleTap(photo) }
                .onHover { hovering in
                    updateHoveredPhoto(photo.id, hovering: hovering)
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
                // 选中行整行落在强调色底上：灰字在棕底上只有 1.5:1，会直接消失。
                // 选中态改用白字，层级交给字号/字重，而不是把灰调亮。
                Text(FileSizeFormatter.format(photo.fileSize))
                    .font(Typography.captionMono)
                    .foregroundStyle(selectionForeground(photo) ?? Surface.textSecondary)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(LayoutMetrics.tableSizeColumn)

            TableColumn(String(localized: "tableColumnDate", defaultValue: "日期")) { photo in
                Text(DateFormatters.listDateTime.string(
                    from: metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
                ))
                    .font(Typography.captionMono)
                    .foregroundStyle(selectionForeground(photo) ?? Surface.textSecondary)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(LayoutMetrics.tableDateColumn)

            TableColumn(Copy.tableColumnRating) { photo in
                // 选中行整行落在强调色底上：墨色星只有 2.3:1、灰点是 1.5:1，和灰字一样会消失。
                // 选中态统一转白，空点用 0.8 白保留「未评」与「已评」的层级差。
                let isSelected = selection.contains(photo.id)
                let showsRatingMetadata = photo.rating > 0
                    || isSelected
                    || hoveredPhotoID == photo.id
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
                                .foregroundStyle(filled
                                    ? (isSelected ? (controlActiveState == .key ? Color.white : Surface.textPrimary) : Surface.textPrimary)
                                    : (isSelected ? (controlActiveState == .key ? Color.white.opacity(0.8) : Surface.textSecondary) : Surface.textSecondary))
                                // 18pt 节奏紧排，5 颗共 90pt；高度仍是 24pt。
                                // 横向低于 24pt 基线是按产品要求做的密度取舍（指针环境）。
                                .frame(width: 18, height: 24)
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
                .onHover { updateHoveredPhoto(photo.id, hovering: $0) }
                .opacity(showsRatingMetadata ? 1 : 0)
                .disabled(!showsRatingMetadata)
                .accessibilityHidden(!showsRatingMetadata)
                .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(LayoutMetrics.tableRatingColumn)

            TableColumn(String(localized: "tableColumnColorLabel", defaultValue: "色标")) { photo in
                // 无色标只在网格与列表里画空心方框，描边颜色跟评分点的前景走；
                // 已上色标仍用系统分隔线描边，避免给色块再套一圈彩色轮廓。
                let isSelected = selection.contains(photo.id)
                let showsColorMetadata = photo.colorLabel != nil
                    || isSelected
                    || hoveredPhotoID == photo.id
                let chipBorder: NSColor = photo.colorLabel == nil
                    ? (isSelected
                        ? (controlActiveState == .key ? .white : InkPalette.primaryNSColor)
                        : InkPalette.secondaryNSColor)
                    : .separatorColor
                ListColorLabelButton(photo: photo, actions: contextMenuActions, borderColor: chipBorder)
                    .frame(width: 24, height: 24)
                    .onHover { updateHoveredPhoto(photo.id, hovering: $0) }
                    .opacity(showsColorMetadata ? 1 : 0)
                    .disabled(!showsColorMetadata)
                    .accessibilityHidden(!showsColorMetadata)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(60)

        }
        .tableStyle(.inset)
        // The list shares the content canvas with the grid and the viewer:
        // hide the native table background so the page matte shows through,
        // and keep the toolbar above it a separate layer.
        .scrollContentBackground(.hidden)
        .background(Surface.contentCanvas)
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
            hoverClearTask?.cancel()
            // 整个列表被换掉（切成网格、清空筛选）时，登记的行都已经不在屏幕上了。
            transitionSources?.removeAll()
        }
    }

    /// 列表的评分/色标只在有值、悬停或选中时出现；离开后延迟清除，
    /// 让指针从名称列移到评分列时元数据不会先闪掉。
    private func updateHoveredPhoto(_ id: UUID, hovering: Bool) {
        if hovering {
            hoverClearTask?.cancel()
            hoverClearTask = nil
            hoveredPhotoID = id
            return
        }
        hoverClearTask?.cancel()
        hoverClearTask = Task {
            try? await Task.sleep(nanoseconds: 140_000_000)
            guard !Task.isCancelled, hoveredPhotoID == id else { return }
            hoveredPhotoID = nil
        }
    }

    /// 选中行的前景色。窗口是 key 时系统把强调色压暗，白字达标；
    /// 窗口失焦时选中底变成浅灰，白字会消失，于是退回墨色。
    private func selectionForeground(_ photo: Photo) -> Color? {
        guard selection.contains(photo.id) else { return nil }
        return controlActiveState == .key ? .white : Surface.textPrimary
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
                selection: .shared(photo.colorLabel),
                target: self,
                action: #selector(selectColor(_:))
            )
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
            image = nil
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
