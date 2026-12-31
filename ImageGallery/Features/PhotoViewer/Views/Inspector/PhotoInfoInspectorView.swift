//
//  PhotoInfoInspectorView.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  Panel layout follows the shared ImageGallery inspector components.

import AppKit
import SwiftUI
import SwiftData

/// 右侧 Inspector 面板
struct PhotoInfoInspectorView: View {
    let photo: Photo?
    let scrollMemory: PanelScrollMemory
    var metadata: PhotoMetadataSnapshot? = nil
    var pdfPageCount: Int? = nil
    var playbackInfo: PlaybackFileInfo? = nil

    private var dimensions: (width: Int, height: Int)? {
        guard let photo, PhotoInfoInspectorPresentation.showsImageMeasurements(for: photo.fileURL) else { return nil }
        if let size = playbackInfo?.dimensions { return size }
        guard photo.width > 0, photo.height > 0 else { return nil }
        return (photo.width, photo.height)
    }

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

    @State private var analysisCache = LocalVisionCache()

    // EXIF section 可折叠。
    @State private var isEXIFExpanded: Bool = false
    /// The field-style DatePicker accepts keyboard input just like the note
    /// editor. Keep its focus visible to the responsive presentation policy
    /// so a width change cannot re-parent the inspector mid-edit.
    @FocusState private var isCaptureDateFocused: Bool
    @State private var isNoteEditing = false
    @State var showAllInspectorTags = false
    @State private var captureDateDraftProtection: LibraryMutationPublication.DraftToken?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rowSpacing: CGFloat {
        AppRuntimeEnvironment.densitySample?.inspector ?? PhotoInfoInspectorMetrics.rowSpacing
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsHeader {
                HStack(spacing: Spacing.sm) {
                    InspectorHeading(title: Copy.Accessibility.toolbarInspectorLabel) { EmptyView() }
                    Spacer(minLength: 0)
                    InspectorCloseButton(
                        label: Copy.Panel.inspectorCloseLabel, identifier: "photoInfoInspectorClose", action: onClose
                    )
                }
                .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
                .padding(.vertical, Spacing.md)

                Rectangle().fill(Surface.WorkspaceLayer.rule).frame(height: 1).accessibilityHidden(true)
            }

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.sectionSpacing) {
                    InspectorSection(title: Copy.Panel.inspectorSectionAlbum, rowSpacing: rowSpacing) {
                        if let photo {
                            ratingMenu(for: photo)
                            colorSwatchRow(for: photo)
                            tagChips(for: photo)
                            albumMenu(for: photo)
                            inspectorControlRow(label: Copy.Panel.inspectorLabelNote, alignment: .center) {
                                PhotoNoteEditor(
                                    photo: photo,
                                    isEditingText: $isNoteEditing,
                                    onCommit: onUpdateNote
                                )
                                .id(photo.id)
                            }
                        } else {
                            inspectorRow(label: Copy.Panel.inspectorLabelRating, value: Copy.Feedback.detailNoRating)
                            inspectorRow(label: String(localized: "colorLabel", defaultValue: "色标"), value: PhotoColorLabelPresentation.name(for: nil))
                            inspectorRow(label: Copy.Panel.inspectorLabelTags, value: Copy.Panel.inspectorNoTags)
                            inspectorRow(label: Copy.Navigation.sidebarSectionAlbums, value: Copy.Library.batchInfoNoneValue)
                        }
                    }

                    InspectorSection(title: Copy.Panel.inspectorSectionBasic, divided: true, rowSpacing: rowSpacing) {
                        if let photo {
                            inspectorControlRow(label: Copy.Panel.inspectorLabelFilename) {
                                Button { onRename(photo) } label: {
                                    Text(verbatim: photo.filename)
                                        .font(Typography.panelFieldValue)
                                        .lineLimit(2)
                                        .truncationMode(.middle)
                                        .lineSpacing(Spacing.xxs)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .multilineTextAlignment(.trailing)
                                        .frame(maxWidth: .infinity, minHeight: PhotosChromeRhythm.panelActionHeight, alignment: .trailing)
                                }
                                .buttonStyle(.plain)
                                .help("\(Copy.Navigation.renamePhotoTitle)\n\(photo.filename)")
                                .accessibilityIdentifier("photoInfoRename")
                            }
                        } else {
                            inspectorRow(label: Copy.Panel.inspectorLabelFilename, value: "—")
                        }
                        if let photo {
                            inspectorRow(label: String(localized: "tableColumnFileType", defaultValue: "文件类型"),
                                         value: MediaFileTypePresentation.name(for: photo.fileURL))
                        }
                        if let photo {
                            inspectorControlRow(label: String(localized: "inspectorMaterialDate", defaultValue: "素材日期")) {
                                VStack(alignment: .trailing, spacing: Spacing.xxs) {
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
                                        .lineSpacing(Spacing.xxs)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .multilineTextAlignment(.trailing)
                                        .accessibilityIdentifier("photoInfoDateSource")
                                }
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                        }
                        inspectorRow(label: Copy.Panel.inspectorLabelFileSize,
                                     value: photo.map { FileSizeFormatter.format($0.fileSize) } ?? "—")
                            .accessibilityIdentifier("photoInfoFileSize")
                        if let pdfPageCount, pdfPageCount > 0 {
                            inspectorRow(label: String(localized: "inspectorPDFPages", defaultValue: "页数"),
                                         value: String.localizedStringWithFormat(
                                            String(localized: "inspectorPDFPageCount", defaultValue: "%lld 页"), pdfPageCount))
                                .accessibilityIdentifier("photoInfoPDFPageCount")
                        }
                        if let playbackInfo, let duration = MediaPlaybackTime.durationLabel(playbackInfo.duration) {
                            inspectorRow(label: String(localized: "inspectorMediaDuration", defaultValue: "时长"),
                                         value: duration)
                                .accessibilityIdentifier("photoInfoDuration")
                        }
                        if let dimensions {
                            inspectorRow(label: Copy.Panel.inspectorLabelDimensions,
                                         value: Copy.Panel.imageDimensions(width: dimensions.width, height: dimensions.height))
                            inspectorRow(label: String(localized: "inspectorAspectRatio", defaultValue: "比例"),
                                         value: PhotoInfoInspectorLocation.aspectRatio(width: dimensions.width, height: dimensions.height))
                        }
                    }

                    InspectorSection(title: Copy.Panel.inspectorSectionLocation, divided: true, rowSpacing: rowSpacing) {
                        if let photo {
                            inspectorControlRow(label: Copy.Panel.inspectorLabelPath) {
                                FilePathReadout(path: photo.fileURL.path, label: Copy.Panel.inspectorLabelPath, identifier: "photoInfoPath", startsCollapsed: true)
                                    .font(Typography.panelFieldValue)
                                    .foregroundStyle(Surface.textPrimary)
                            }
                            inspectorControlRow(label: Copy.Panel.inspectorLabelFolder) {
                                Button {
                                    NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                                } label: {
                                    Text(Copy.Navigation.revealInFinder)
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
                        InspectorSection(title: String(localized: "webSourceSection", defaultValue: "网页来源"), rowSpacing: rowSpacing) {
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
                                    inspectorRow(label: Copy.Panel.inspectorLabelCamera, value: camera)
                                }
                                if let lens = metadata.lens {
                                    inspectorRow(label: Copy.Panel.inspectorLabelLens, value: lens)
                                }
                                if let focal = metadata.formattedFocalLength {
                                    inspectorRow(label: Copy.Panel.inspectorLabelFocalLength, value: focal)
                                }
                                if let aperture = metadata.formattedAperture {
                                    inspectorRow(label: Copy.Panel.inspectorLabelAperture, value: aperture)
                                }
                                if let shutter = metadata.formattedShutterSpeed {
                                    inspectorRow(label: Copy.Panel.inspectorLabelShutter, value: shutter)
                                }
                                if let iso = metadata.iso {
                                    inspectorRow(label: Copy.Panel.inspectorLabelISO, value: "ISO \(iso)")
                                }
                            }
                            .padding(.top, Spacing.sm)
                        } label: {
                            HStack {
                                Text(Copy.Panel.inspectorSectionEXIF)
                                    .font(Typography.panelGroupTitle)
                                    .foregroundStyle(Surface.textSecondary)
                            }
                        }
                        .accessibilityIdentifier("photoInfoEXIFDisclosure")
                    }

                    if let photo, !photo.isInTrash, LibraryMediaKind.candidate(for: photo.fileURL) == .image {
                        let input = VisionInput(id: photo.id, url: photo.fileURL, hash: photo.fileHash)
                        LocalVisionSection(input: input, cache: analysisCache)
                            .id(input)
                    }
                }
                .padding(PhotosChromeRhythm.horizontalInset)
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
            .modifier(RememberPanelScroll(scrollMemory))
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Accessibility.toolbarInspectorLabel)
        .accessibilityIdentifier("photoInfoInspector")
        .onChange(of: isNoteEditing) { _, _ in
            isEditingText = isNoteEditing || isCaptureDateFocused
        }
        // DatePicker may be removed together with a floating panel before
        // AppKit reports its final focus transition. Always release the
        // shared editing gate when this inspector leaves its presentation.
        .onDisappear {
            analysisCache = LocalVisionCache()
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
