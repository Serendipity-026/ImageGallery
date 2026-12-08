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
    var pdfPageCount: Int? = nil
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
    @State private var isNoteEditing = false
    @State private var captureDateDraftProtection: LibraryMutationPublication.DraftToken?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if showsHeader {
                HStack(spacing: Spacing.sm) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(Copy.toolbarInspectorLabel)
                            .font(Typography.panelTitle)

                        if let photo {
                            Text(photo.filename)
                                .font(Typography.panelSupporting)
                                .foregroundStyle(Surface.textSecondary)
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
                            .foregroundStyle(Surface.textSecondary)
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
                    inspectorSection(title: Copy.inspectorSectionAlbum) {
                        if let photo {
                            ratingMenu(for: photo)
                            inspectorControlRow(label: String(localized: "colorLabel", defaultValue: "色标")) {
                                InspectorColorLabelMenu(selection: .shared(photo.colorLabel), identifier: "photoInfoColorLabel") { value in
                                    onSetColorLabel(photo, value)
                                }
                            }
                            tagMenu(for: photo)
                            albumMenu(for: photo)
                        } else {
                            inspectorRow(label: Copy.inspectorLabelRating, value: Copy.detailNoRating)
                            inspectorRow(label: String(localized: "colorLabel", defaultValue: "色标"), value: PhotoColorLabelPresentation.name(for: nil))
                            inspectorRow(label: Copy.inspectorLabelTags, value: Copy.inspectorNoTags)
                            inspectorRow(label: Copy.addToAlbum, value: Copy.batchInfoNoneValue)
                        }
                    }

                    if let photo {
                        inspectorSection(title: Copy.inspectorLabelNote) {
                            PhotoNoteEditor(
                                photo: photo,
                                isEditingText: $isNoteEditing,
                                onCommit: onUpdateNote
                            )
                            .id(photo.id)
                        }

                    }

                    inspectorSection(title: Copy.inspectorSectionBasic) {
                        if let photo {
                            inspectorControlRow(label: Copy.inspectorLabelFilename) {
                                Button { onRename(photo) } label: {
                                    Text(photo.filename).font(Typography.panelFieldValue).lineLimit(2).truncationMode(.middle)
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
                            inspectorRow(label: String(localized: "tableColumnFileType", defaultValue: "文件类型"),
                                         value: MediaFileTypePresentation.name(for: photo.fileURL))
                        }
                        if let pdfPageCount, pdfPageCount > 0 {
                            inspectorRow(label: String(localized: "inspectorPDFPages", defaultValue: "页数"),
                                         value: String.localizedStringWithFormat(
                                            String(localized: "inspectorPDFPageCount", defaultValue: "%lld 页"), pdfPageCount))
                                .accessibilityIdentifier("photoInfoPDFPageCount")
                        }
                        if let photo {
                            inspectorControlRow(label: String(localized: "inspectorMaterialDate", defaultValue: "素材日期")) {
                                VStack(alignment: .leading, spacing: Spacing.xxs) {
                                    DatePicker(
                                        String(localized: "inspectorMaterialDate", defaultValue: "素材日期"),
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
                                        isEditingText = isCaptureDateFocused || isNoteEditing
                                        captureDateDraftProtection?.end()
                                        if isFocused, let context = photo.modelContext {
                                            captureDateDraftProtection = LibraryMutationPublication.beginDraft(affecting: [photo.id], in: context)
                                        } else {
                                            captureDateDraftProtection = nil
                                        }
                                    }
                                    .accessibilityLabel(String(localized: "inspectorMaterialDate", defaultValue: "素材日期"))
                                    .accessibilityIdentifier("photoCaptureDateEditor")
                                    Text(PhotoInfoInspectorPresentation.dateSourceDescription(metadata?.captureDateSource))
                                        .font(Typography.panelSupporting)
                                        .foregroundStyle(Surface.textSecondary)
                                        .accessibilityIdentifier("photoInfoDateSource")
                                }
                            }
                        }
                        if let photo, PhotoInfoInspectorPresentation.showsImageMeasurements(for: photo.fileURL) {
                            inspectorRow(label: Copy.inspectorLabelDimensions,
                                         value: photo.width > 0 && photo.height > 0
                                            ? Copy.imageDimensions(width: photo.width, height: photo.height) : "—")
                            inspectorRow(label: String(localized: "inspectorAspectRatio", defaultValue: "比例"),
                                         value: PhotoInfoInspectorLocation.aspectRatio(width: photo.width, height: photo.height))
                        }
                        inspectorRow(label: Copy.inspectorLabelFileSize,
                                     value: photo.map { ByteCountFormatter.string(fromByteCount: $0.fileSize, countStyle: .file) } ?? "—")
                    }

                    inspectorSection(title: Copy.inspectorSectionLocation) {
                        inspectorRow(label: Copy.inspectorLabelPath,
                                     value: photo?.fileURL.path ?? "—",
                                     maximumLines: 2)
                        if let photo {
                            inspectorControlRow(label: Copy.inspectorLabelFolder) {
                                Button {
                                    NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                                } label: {
                                    Text(Copy.revealInFinder)
                                        .font(Typography.panelFieldValue)
                                        .underline()
                                        .foregroundStyle(InkPalette.link)
                                        .frame(minHeight: 24, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("photoInfoRevealInFinder")
                            }
                        }

                    }

                    if let photo, [photo.sourcePageURL, photo.sourceImageURL].compactMap({ $0 }).contains(where: WebImageImportRequest.isSupportedRemoteURL) {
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
                                    .font(Typography.panelGroupTitle)
                                    .foregroundStyle(Surface.textSecondary)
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
        .onChange(of: isNoteEditing) { _, _ in
            isEditingText = isNoteEditing || isCaptureDateFocused
        }
        // DatePicker may be removed together with a floating panel before
        // AppKit reports its final focus transition. Always release the
        // shared editing gate when this inspector leaves its presentation.
        .onDisappear {
            isNoteEditing = false
            isCaptureDateFocused = false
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
}
