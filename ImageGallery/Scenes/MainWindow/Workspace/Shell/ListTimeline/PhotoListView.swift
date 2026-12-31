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

    @Environment(\.locale) private var locale
    @Environment(\.appAccent) private var accent
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var isTableFocused: Bool
    @State private var rowsToFillViewport = Int.max
    /// 窗口失焦时 AppKit 把 Table 的选中底换成浅灰；此时白字会消失，需要退回墨色。
    @Environment(\.controlActiveState) private var controlActiveState
    @State private var hoverWarmupTask: Task<Void, Never>?
    @Environment(PhotoListTransitionSources.self) private var transitionSources: PhotoListTransitionSources?

    var body: some View {
        ScrollViewReader { proxy in
            table
                .task {
                    // Table may not apply an initial scrollPosition binding.
                    // Reveal only the nearest edge, keeping visible rows still.
                    let target = selection.singleSelectedID ?? scrollAnchorPhotoID
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    if let target { proxy.scrollTo(target) }
                    focusTableIfAllowed()
                }
                .onChange(of: keyboardFocusRestoreID) { _, id in
                    guard let id, selection.contains(id) || id == selection.singleSelectedID else { return }
                    proxy.scrollTo(id)
                    focusTableIfAllowed()
                }
        }
    }

    private var table: some View {
        Table(photos, selection: tableSelection) {
            TableColumn(String(localized: "tableColumnName", defaultValue: "名称")) { photo in
                HStack(spacing: Spacing.sm) {
                    PhotoTableThumbnail(photo: photo)
                        .padding(.vertical, LayoutMetrics.tableRowInset)
                    HighlightedText(text: photo.filename, query: searchText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(selectionForeground(photo) ?? Surface.textPrimary)
                        .help(photo.filename)

                }
                .background {
                    if usesBatchFill && selection.contains(photo.id) {
                        BatchRowBackground(active: controlActiveState == .key, accent: accent)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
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
                .simultaneousGesture(singleSelectionTap(photo))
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
                    .font(Typography.tableMetadata)
                    .lineLimit(1)
                    .accessibilityIdentifier("listFileSize")
                    .foregroundStyle(selectionForeground(photo) ?? Surface.textSecondary)
                    .photoContextMenu(photo, actions: contextMenuActions, alignment: .trailing, onOpen: onDoubleTap)
                    .simultaneousGesture(singleSelectionTap(photo))
            }
            .width(LayoutMetrics.tableSizeColumn)
            .alignment(.trailing)

            TableColumn(String(localized: "tableColumnDate", defaultValue: "日期")) { photo in
                Text(verbatim: DateFormatters.listDateTime(
                    metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt, locale: locale
                ))
                    .font(Typography.tableMetadata)
                    .lineLimit(1)
                    .accessibilityIdentifier("listFileDate")
                    .foregroundStyle(selectionForeground(photo) ?? Surface.textSecondary)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
                    .simultaneousGesture(singleSelectionTap(photo))
            }
            .width(LayoutMetrics.tableDateColumn)

            TableColumn(Copy.tableColumnRating) { photo in
                let selectedInk = selectionForeground(photo)
                let scope = contextMenuActions.scope(for: photo)
                HStack(spacing: 0) {
                    ForEach(1...5, id: \.self) { star in
                        let choice = RatingChoice(current: photo.rating, star: star)
                        let filled = choice.filled
                        Button {
                            contextMenuActions.toggleStar(star, on: photo)
                        } label: {
                            Image(systemName: choice.symbol)
                                .font(filled ? Typography.tableRatingFilledIcon : Typography.tableRatingEmptyIcon)
                                .foregroundStyle(filled
                                    ? (selectedInk ?? Surface.textPrimary)
                                    : (selectedInk?.opacity(0.8) ?? Surface.textSecondary))
                                // 18pt 节奏紧排，5 颗共 90pt；高度仍是 24pt。
                                // 横向低于 24pt 基线是按产品要求做的密度取舍（指针环境）。
                                .frame(width: 18, height: LayoutMetrics.compactControlHeight)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.xs)))
                        .accessibilityAddTraits(choice.clears ? .isSelected : [])
                        .help(scope?.label(for: star) ?? (choice.clears
                            ? String(localized: "photoRatingClearHint", defaultValue: "清除评分")
                            : String(format: String(localized: "photoRatingSetHint", defaultValue: "设为 %ld 星"), star)))
                        .accessibilityLabel(scope?.label(for: star) ?? (choice.clears
                            ? String(format: String(localized: "photoRatingClearLabel", defaultValue: "清除 %@ 的评分"), photo.filename)
                            : String(format: String(localized: "photoRatingSetLabel", defaultValue: "%@ 设为 %ld 星"), photo.filename, star)))
                        .accessibilityIdentifier("listPhotoRating-\(photo.id.uuidString)-\(star)")
                    }
                }
                .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(LayoutMetrics.tableRatingColumn)

            TableColumn(String(localized: "tableColumnColorLabel", defaultValue: "色标")) { photo in
                // 无色标只在网格与列表里画空心方框，描边颜色跟评分点的前景走；
                // 已上色标仍用系统分隔线描边，避免给色块再套一圈彩色轮廓。
                let chipBorder: NSColor = photo.colorLabel == nil
                    ? (selection.contains(photo.id)
                        ? (usesWhiteInk ? .white : InkPalette.primaryNSColor)
                        : InkPalette.secondaryNSColor)
                    : .separatorColor
                ListColorLabelButton(photo: photo, actions: contextMenuActions, borderColor: chipBorder)
                    .frame(width: 24, height: 24)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
            }
            .width(60)

            TableColumn(String(localized: "tableColumnFileType", defaultValue: "文件类型")) { photo in
                Text(MediaFileTypePresentation.name(for: photo.fileURL))
                    .font(Typography.caption)
                    .foregroundStyle(selectionForeground(photo) ?? Surface.textSecondary)
                    .photoContextMenu(photo, actions: contextMenuActions, onOpen: onDoubleTap)
                    .simultaneousGesture(singleSelectionTap(photo))
            }
            .width(100)
        }
        .tableStyle(.inset)
        .environment(\.defaultMinListRowHeight, LayoutMetrics.tableRowMinimum)
        // The native table stripes empty rows too. Use the padded preview as a
        // conservative lower bound for row height before enabling stripes.
        .alternatingRowBackgrounds(photos.count >= rowsToFillViewport ? .enabled : .disabled)
        .onGeometryChange(for: Int.self) { proxy in
            Int(ceil(proxy.size.height / LayoutMetrics.tableRowMinimum))
        } action: { rowsToFillViewport = $0 }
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
        .onDisappear {
            hoverWarmupTask?.cancel()
            // 整个列表被换掉（切成网格、清空筛选）时，登记的行都已经不在屏幕上了。
            transitionSources?.removeAll()
        }
    }

    /// After a drawer closes, AppKit can consume a click just to focus
    /// the table. Collapse a batch only on plain taps in read-only cells.
    private func singleSelectionTap(_ photo: Photo) -> some Gesture {
        TapGesture().onEnded {
            let flags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
            guard flags.intersection([.command, .shift, .control, .option]).isEmpty else { return }
            // Let AppKit finish its mouse-up selection transaction first.
            Task { @MainActor in
                guard selection.singleSelectedID != photo.id else { return }
                selection = selection.selectingSingle(photo.id)
            }
        }
    }

    private var usesBatchFill: Bool {
        selection.selectedIDs.count > 1 && contrast == .standard && !increaseContrastOverride
    }

    private var usesWhiteInk: Bool { !usesBatchFill && controlActiveState == .key }

    private func selectionForeground(_ photo: Photo) -> Color? {
        guard selection.contains(photo.id) else { return nil }
        return usesWhiteInk ? .white : Surface.textPrimary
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
        guard let photo = selection.activationTarget(in: photos) else { return .ignored }
        onDoubleTap(photo)
        return .handled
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

private extension View {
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

private struct PhotoTableThumbnail: View {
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
