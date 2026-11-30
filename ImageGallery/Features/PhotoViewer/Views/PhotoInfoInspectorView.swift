//
//  PhotoInfoInspectorView.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  视觉规范 (macOS Photos 真版):
//   - Viewer-owned trailing inspector stays inside the main window
//   - section header: secondary, semibold caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: Viewer-owned floating-presentation state
//   - I 键 toggle
//
//  分组字段:
//   - 可编辑信息: note
//   - 基础信息: filename / capture date / dimensions / fileSize
//   - 文件位置: fileURL.path / parent folder name (如果有)
//   - 整理: tags / albums / rating are directly actionable
//

import AppKit
import SwiftUI
import SwiftData

/// 右侧 Inspector 面板
struct PhotoInfoInspectorView: View {
    let photo: Photo?
    var metadata: PhotoMetadataSnapshot? = nil
    var albumNames: [String] = []
    var albums: [Folder] = []
    var albumIDs: Set<UUID> = []
    var tags: [Tag] = []
    var showsHeader: Bool = true
    @Binding var isEditingText: Bool
    var onRename: (Photo) -> Void = { _ in }
    var onSetRating: (Photo, Int) -> Void = { _, _ in }
    var onSetColorLabel: (Photo, String?) -> Void = { _, _ in }
    let onUpdateNote: (Photo, String) -> Bool
    var onUpdateCaptureDate: (Photo, Date) -> Bool = { _, _ in false }
    var onSetTagMembership: (Photo, Tag, Bool) -> Void = { _, _, _ in }
    var onSetAlbumMembership: (Photo, Folder, Bool) -> Void = { _, _, _ in }
    let onClose: () -> Void

    // EXIF section 可折叠。
    @State private var isEXIFExpanded: Bool = false
    /// The field-style DatePicker accepts keyboard input just like the note
    /// editor. Keep its focus visible to the responsive presentation policy
    /// so a width change cannot re-parent the inspector mid-edit.
    @FocusState private var isCaptureDateFocused: Bool
    @State private var captureDateDraftProtection: LibraryMutationPublication.DraftToken?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if showsHeader {
                HStack(spacing: Spacing.sm) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(Copy.toolbarInspectorLabel)
                            .font(PhotoInfoInspectorTypography.headerTitle)

                        if let photo {
                            Text(photo.filename)
                                .font(Typography.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .accessibilityIdentifier("photoInfoInspectorFilename")
                        }
                    }

                    Spacer()

                    Button {
                        onClose()
                    } label: {
                        Image(systemName: IconNames.xmark)
                            .font(Typography.caption2)
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(Copy.inspectorCloseLabel)
                    .accessibilityLabel(Copy.inspectorCloseLabel)
                    .accessibilityIdentifier("photoInfoInspectorClose")
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)

                Divider()
            }

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.sectionSpacing) {
                    if let photo {
                        inspectorSection(title: Copy.inspectorSectionEditable) {
                            Text(Copy.inspectorLabelNote)
                                .font(PhotoInfoInspectorTypography.fieldLabel)
                                .foregroundStyle(.secondary)

                            PhotoNoteEditor(
                                photo: photo,
                                isEditingText: $isEditingText,
                                onCommit: onUpdateNote
                            )
                            .id(photo.id)
                        }

                        Divider()
                    }

                    inspectorSection(title: Copy.inspectorSectionBasic) {
                        if let photo {
                            inspectorControlRow(label: Copy.inspectorLabelFilename) {
                                Button { onRename(photo) } label: {
                                    Text(photo.filename).lineLimit(2).truncationMode(.middle)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                                .help(Copy.renamePhotoTitle)
                                .accessibilityIdentifier("photoInfoRename")
                            }
                        } else {
                            inspectorRow(label: Copy.inspectorLabelFilename, value: "—")
                        }
                        if let photo {
                            inspectorControlRow(label: Copy.inspectorLabelTakenAt) {
                                DatePicker(
                                    Copy.inspectorLabelTakenAt,
                                    selection: Binding(
                                        get: { metadata?.capturedAt ?? photo.importedAt },
                                        set: { _ = onUpdateCaptureDate(photo, $0) }
                                    ),
                                    displayedComponents: [.date, .hourAndMinute]
                                )
                                .labelsHidden()
                                .datePickerStyle(.field)
                                .controlSize(.small)
                                .focused($isCaptureDateFocused)
                                .onChange(of: isCaptureDateFocused) { _, isFocused in
                                    isEditingText = isFocused
                                    captureDateDraftProtection?.end()
                                    if isFocused, let context = photo.modelContext {
                                        captureDateDraftProtection = LibraryMutationPublication.beginDraft(affecting: [photo.id], in: context)
                                    } else {
                                        captureDateDraftProtection = nil
                                    }
                                }
                                .accessibilityLabel(Copy.inspectorLabelTakenAt)
                                .accessibilityIdentifier("photoCaptureDateEditor")
                            }
                        }
                        inspectorRow(label: Copy.inspectorLabelDimensions,
                                     value: photo.map { photo in
                                         photo.width > 0 && photo.height > 0
                                             ? Copy.imageDimensions(width: photo.width, height: photo.height)
                                             : "—"
                                     } ?? "—")
                        inspectorRow(label: String(localized: "inspectorAspectRatio", defaultValue: "比例"),
                                     value: photo.map { PhotoInfoInspectorLocation.aspectRatio(width: $0.width, height: $0.height) } ?? "—")
                        inspectorRow(label: Copy.inspectorLabelFileSize,
                                     value: photo.map { ByteCountFormatter.string(fromByteCount: $0.fileSize, countStyle: .file) } ?? "—")
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionAlbum) {
                        if let photo {
                            tagMenu(for: photo)
                            albumMenu(for: photo)
                            ratingMenu(for: photo)
                            inspectorControlRow(label: String(localized: "colorLabel", defaultValue: "色标")) {
                                InspectorColorLabelMenu(selection: .shared(photo.colorLabel), identifier: "photoInfoColorLabel") { value in
                                    onSetColorLabel(photo, value)
                                }
                            }
                        } else {
                            inspectorRow(label: Copy.inspectorLabelTags, value: Copy.inspectorNoTags)
                            inspectorRow(label: Copy.addToAlbum, value: Copy.batchInfoNoneValue)
                            inspectorRow(label: Copy.inspectorLabelRating, value: Copy.detailNoRating)
                            inspectorRow(label: String(localized: "colorLabel", defaultValue: "色标"), value: PhotoColorLabelPresentation.name(for: nil))
                        }
                    }


                    Divider()

                    inspectorSection(title: Copy.inspectorSectionLocation) {
                        inspectorRow(label: Copy.inspectorLabelPath,
                                     value: photo?.fileURL.path ?? "—",
                                     maximumLines: 2)
                        if let photo {
                            inspectorControlRow(label: Copy.inspectorLabelFolder) {
                                Button(Copy.revealInFinder) {
                                    NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                                }
                                .buttonStyle(.link)
                                .accessibilityIdentifier("photoInfoRevealInFinder")
                            }
                        }

                    }

                    if let photo, [photo.sourcePageURL, photo.sourceImageURL].compactMap({ $0 }).contains(where: WebImageImportRequest.isSupportedRemoteURL) {
                        Divider()
                        inspectorSection(title: String(localized: "webSourceSection", defaultValue: "网页来源")) {
                            if let source = photo.sourcePageURL, WebImageImportRequest.isSupportedRemoteURL(source) {
                                webSourceRow(label: String(localized: "webSourcePage", defaultValue: "来源网页"), url: source, identifier: "photoInfoWebSource")
                            }
                            if let source = photo.sourceImageURL, WebImageImportRequest.isSupportedRemoteURL(source) {
                                webSourceRow(label: String(localized: "webSourceImage", defaultValue: "图片地址"), url: source, identifier: "photoInfoWebImageSource")
                            }
                        }
                    }

                    if let metadata, metadata.hasEXIFSummary {
                        Divider()

                        DisclosureGroup(isExpanded: $isEXIFExpanded) {
                            VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.rowSpacing) {
                                if let camera = metadata.camera {
                                    inspectorRow(label: Copy.inspectorLabelCamera, value: camera)
                                }
                                if let lens = metadata.lens {
                                    inspectorRow(label: Copy.inspectorLabelLens, value: lens)
                                }
                                if let focal = metadata.formattedFocalLength {
                                    inspectorRow(label: Copy.inspectorLabelFocalLength, value: focal)
                                }
                                if let aperture = metadata.formattedAperture {
                                    inspectorRow(label: Copy.inspectorLabelAperture, value: aperture)
                                }
                                if let shutter = metadata.formattedShutterSpeed {
                                    inspectorRow(label: Copy.inspectorLabelShutter, value: shutter)
                                }
                                if let iso = metadata.iso {
                                    inspectorRow(label: Copy.inspectorLabelISO, value: "ISO \(iso)")
                                }
                            }
                            .padding(.top, Spacing.sm)
                        } label: {
                            HStack {
                                Text(Copy.inspectorSectionEXIF)
                                    .font(Typography.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("photoInfoEXIFDisclosure")
                    }
                }
                .padding(Spacing.md)
                // Treat sections as one unit so photo changes cross-fade instead
                // of row-diffing. Optional UUID is Hashable, and keeping nil
                // stable avoids creating a fresh identity on every redraw while
                // the inspector has no current photo.
                .id(photo?.id)
                .transition(.opacity)
                .animation(
                    Animations.resolved(Animations.imageReveal, reduceMotion: reduceMotion),
                    value: photo?.id
                )
            }
            // Keep the inspector as a quiet native column. The system reveals
            // its scroller while needed, rather than permanently reserving a
            // visual rail beside short metadata sections.
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.toolbarInspectorLabel)
        .accessibilityIdentifier("photoInfoInspector")
        // DatePicker may be removed together with a floating panel before
        // AppKit reports its final focus transition. Always release the
        // shared editing gate when this inspector leaves its presentation.
        .onDisappear {
            isEditingText = false
            captureDateDraftProtection?.end()
            captureDateDraftProtection = nil
        }
        .onChange(of: photo?.id) { _, _ in
            captureDateDraftProtection?.end()
            captureDateDraftProtection = nil
            isCaptureDateFocused = false
        }
    }

    /// section 容器 — header + rows
    @ViewBuilder
    private func inspectorSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.rowSpacing) {
            Text(title)
                .font(PhotoInfoInspectorTypography.sectionTitle)
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func webSourceRow(label: String, url: URL, identifier: String) -> some View {
        inspectorControlRow(label: label) {
            HStack {
                Link(url.host ?? url.absoluteString, destination: url)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(url.absoluteString)
                    .accessibilityIdentifier(identifier)
                Spacer(minLength: 0)
                Button(Copy.copyAction) { copyToPasteboard(url.absoluteString) }
                    .controlSize(.small)
                    .accessibilityLabel("\(Copy.copyAction) \(label)")
                    .accessibilityIdentifier(identifier + "Copy")
            }
        }
    }

    @ViewBuilder
    private func inspectorRow(
        label: String,
        value: String,
        maximumLines: Int = 1
    ) -> some View {
        inspectorControlRow(label: label) {
            Text(value)
                .font(PhotoInfoInspectorTypography.fieldValue)
                .foregroundStyle(.primary)
                .lineLimit(maximumLines)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: maximumLines > 1)
                .textSelection(.enabled)
                .contextMenu {
                    Button(Copy.copyAction) {
                        copyToPasteboard(value)
                    }
                }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value)")
    }

    @ViewBuilder
    private func inspectorControlRow<Content: View>(
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(.secondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            content()
        }
    }

    private func tagMenu(for photo: Photo) -> some View {
        inspectorControlRow(label: Copy.inspectorLabelTags) {
            Menu {
                if tags.isEmpty {
                    Text(Copy.batchInfoNoItems)
                } else {
                    ForEach(tags) { tag in
                        let contains = photo.tags.contains(where: { $0.id == tag.id })
                        Button {
                            onSetTagMembership(photo, tag, !contains)
                        } label: {
                            Label(tag.name, systemImage: contains ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
            } label: {
                Text(tagSummary(for: photo))
                    .font(PhotoInfoInspectorTypography.fieldValue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .accessibilityIdentifier("photoInfoTags")
        }
    }

    private func albumMenu(for photo: Photo) -> some View {
        inspectorControlRow(label: Copy.addToAlbum) {
            Menu {
                if albums.isEmpty {
                    Text(Copy.batchInfoNoItems)
                } else {
                    ForEach(albums) { album in
                        let contains = albumIDs.contains(album.id)
                        Button {
                            onSetAlbumMembership(photo, album, !contains)
                        } label: {
                            Label(album.name, systemImage: contains ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
            } label: {
                Text(albumSummary)
                    .font(PhotoInfoInspectorTypography.fieldValue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .accessibilityIdentifier("photoInfoAlbums")
        }
    }

    private func ratingMenu(for photo: Photo) -> some View {
        inspectorControlRow(label: Copy.inspectorLabelRating) {
            Menu {
                ForEach(0...5, id: \.self) { rating in
                    Button {
                        onSetRating(photo, rating)
                    } label: {
                        if photo.rating == rating {
                            Label(rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating), systemImage: "checkmark")
                        } else {
                            Text(rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating))
                        }
                    }
                }
            } label: {
                Text(photo.rating == 0 ? Copy.detailNoRating : Copy.ratingStars(photo.rating))
                    .font(PhotoInfoInspectorTypography.fieldValue)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .accessibilityIdentifier("photoInfoRating")
        }
    }

    private func tagSummary(for photo: Photo) -> String {
        let names = photo.tags.map(\.name)
        return names.isEmpty ? Copy.inspectorNoTags : names.joined(separator: ", ")
    }

    private var albumSummary: String {
        if !albumNames.isEmpty { return albumNames.joined(separator: ", ") }
        if let fallback = photo?.folder?.name { return fallback }
        return Copy.batchInfoNoneValue
    }

    /// 评分星 — 0-5
    private func ratingText(_ rating: Int) -> String {
        guard rating > 0 else { return "—" }
        return String(repeating: "★", count: rating)
    }

    private func copyToPasteboard(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}

struct InspectorColorLabelMenu: View {
    let selection: PhotoSelectionColorLabel
    let identifier: String
    let onSet: (String?) -> Void

    var body: some View {
        Menu {
            PhotoColorLabelMenuOptions(selection: selection, onSet: onSet)
        } label: {
            if case let .shared(value) = selection {
                Label {
                    Text(summary)
                } icon: {
                    Image(nsImage: PhotoColorLabelPresentation.swatch(for: value))
                        .renderingMode(.original)
                }
                .font(PhotoInfoInspectorTypography.fieldValue)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(summary)
                    .font(PhotoInfoInspectorTypography.fieldValue)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel(String(localized: "colorLabel", defaultValue: "色标"))
        .accessibilityValue(summary)
        .accessibilityIdentifier(identifier)
    }

    private var summary: String {
        switch selection {
        case .mixed: Copy.batchInfoMixedValue
        case let .shared(value): PhotoColorLabelPresentation.name(for: value)
        }
    }

}

struct PhotoColorLabelMenuOptions: View {
    let selection: PhotoSelectionColorLabel
    let onSet: (String?) -> Void

    var body: some View {
        option(nil)
        ForEach(PhotoColorLabelPresentation.colors, id: \.0) { value, _, _ in
            option(value)
        }
    }

    private func option(_ value: String?) -> some View {
        Toggle(isOn: Binding(
            get: { selection == .shared(value) },
            set: { _ in onSet(selection.selecting(value)) }
        )) {
            Label {
                Text(PhotoColorLabelPresentation.name(for: value))
            } icon: {
                Image(nsImage: PhotoColorLabelPresentation.swatch(for: value))
                    .renderingMode(.original)
            }
        }
    }
}

/// File location belongs to the image on disk. Album membership is displayed
/// separately in the organization section and must not be presented as a
/// physical folder.
nonisolated enum PhotoInfoInspectorLocation {
    static func aspectRatio(width: Int, height: Int) -> String {
        guard width > 0, height > 0 else { return "—" }
        var a = width
        var b = height
        while b != 0 { (a, b) = (b, a % b) }
        return "\(width / a):\(height / a)"
    }

    static func folderName(for fileURL: URL) -> String? {
        let folderName = fileURL.deletingLastPathComponent().lastPathComponent
        return folderName.isEmpty ? nil : folderName
    }
}

/// A photo-scoped draft editor. The child identity changes with the selected
/// photo, so its disappearing instance can flush the prior photo before the
/// next draft is initialized.
private struct PhotoNoteEditor: View {
    let photo: Photo
    @Binding var isEditingText: Bool
    let onCommit: (Photo, String) -> Bool

    @State private var draft: String
    @State private var committed: String
    @FocusState private var isFocused: Bool
    @State private var draftProtection: LibraryMutationPublication.DraftToken?

    init(
        photo: Photo,
        isEditingText: Binding<Bool>,
        onCommit: @escaping (Photo, String) -> Bool
    ) {
        self.photo = photo
        self._isEditingText = isEditingText
        self.onCommit = onCommit
        self._draft = State(initialValue: photo.note)
        self._committed = State(initialValue: photo.note)
    }

    var body: some View {
        TextField(Copy.inspectorNotePlaceholder, text: Binding(
            get: { draft },
            set: { draft = $0; updateDraftProtection() }
        ), axis: .vertical)
            .textFieldStyle(.plain)
            .font(Typography.body)
            .lineLimit(3...6)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor).opacity(0.55))
            )
            .overlay {
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .strokeBorder(
                        isFocused ? Color.accentColor.opacity(0.9) : Color.primary.opacity(0.12),
                        lineWidth: isFocused ? 1.5 : 1
                    )
            }
            .focused($isFocused)
            .accessibilityLabel(Copy.inspectorLabelNote)
            .accessibilityHint(Copy.inspectorNoteAccessibilityHint)
            .accessibilityIdentifier("photoInfoNoteEditor")
            .task(id: draft) {
                guard draft != committed else { return }
                do {
                    try await Task.sleep(for: .milliseconds(650))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                commitDraft()
            }
            .onChange(of: isFocused) { _, focused in
                isEditingText = focused
                if !focused { commitDraft() }
            }
            .onChange(of: photo.note) { _, persistedValue in
                guard persistedValue != committed else { return }
                // An undo or another committed edit must also update a
                // focused editor when it has no newer local draft. Otherwise
                // blur/disappearance would save the stale text back again.
                let hasUncommittedDraft = draft != committed
                committed = persistedValue
                if !isFocused || !hasUncommittedDraft {
                    draft = persistedValue
                }
                updateDraftProtection()
            }
            .onDisappear {
                isEditingText = false
                commitDraft()
                draftProtection?.end()
                draftProtection = nil
            }
    }

    private func commitDraft() {
        guard draft != committed else { return }
        let candidate = draft
        if onCommit(photo, candidate) {
            committed = candidate
        } else {
            draft = committed
        }
        updateDraftProtection()
    }

    private func updateDraftProtection() {
        if draft != committed {
            // AppKit-hosted panels need not inherit SwiftData's environment.
            // Use the edited model's actual context, not a default container.
            if draftProtection == nil, let context = photo.modelContext {
                draftProtection = LibraryMutationPublication.beginDraft(affecting: [photo.id], in: context)
            }
        } else {
            draftProtection?.end()
            draftProtection = nil
        }
    }
}

nonisolated enum PhotoInfoInspectorMetrics {
    static let minimumWidth: CGFloat = 300
    static let idealWidth: CGFloat = 320
    static let maximumWidth: CGFloat = 440
    /// The wide viewer's floating inspector includes its 12pt insets on both
    /// sides. Keeping its occupied width explicit lets the responsive policy
    /// preserve the canvas minimum instead of treating the visual margin as
    /// free space.
    static let floatingDrawerWidth: CGFloat = idealWidth + 24
    static let panelMinimumHeight: CGFloat = 480
    static let panelIdealHeight: CGFloat = 620
    static let labelWidth: CGFloat = 72
    static let rowSpacing: CGFloat = PhotosChromeRhythm.inspectorRowSpacing
    static let sectionSpacing: CGFloat = PhotosChromeRhythm.inspectorSectionSpacing
}

/// Semantic type hierarchy for the narrow inspector: section context stays
/// quiet, field labels recede, and values remain comfortably readable.
enum PhotoInfoInspectorTypography {
    static let headerTitle = Typography.headline
    static let sectionTitle = Typography.subheadline.weight(.semibold)
    static let fieldLabel = Typography.caption
    static let fieldValue = Typography.body.monospacedDigit()
}
