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
                    Copy.Accessibility.accessibilityPhotoLabel(
                        photo.filename,
                        rating: photo.rating,
                        selected: selection.contains(photo.id)
                    ) + "，" + PhotoColorLabelPresentation.name(for: photo.colorLabel)
                )
                .accessibilityHint(Copy.Accessibility.a11yOpenPhotoHint)
            }
            .width(min: LayoutMetrics.tableNameColumnMin, ideal: LayoutMetrics.tableNameColumnIdeal)

            TableColumn(Copy.Action.tableColumnSize) { photo in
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

            TableColumn(Copy.Action.tableColumnRating) { photo in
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
        .accessibilityLabel(Copy.Accessibility.a11yPhotoList)
        .accessibilityValue(Copy.Accessibility.a11yGridPhotoCount(photos.count))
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
