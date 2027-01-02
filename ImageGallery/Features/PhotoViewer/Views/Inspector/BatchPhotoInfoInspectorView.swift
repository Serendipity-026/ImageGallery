import SwiftUI

/// A selection-scoped inspector. It makes the distinction between shared and
/// mixed metadata explicit before an edit is applied to every selected photo.
struct BatchPhotoInfoInspectorView: View {
    let photos: [Photo]
    let metadataByPhotoID: [UUID: PhotoMetadataSnapshot]
    let albums: [Folder]
    let albumIDsByPhotoID: [UUID: Set<UUID>]
    let tags: [Tag]
    let onSetRating: (Int) -> Void
    let onSetColorLabel: (String?) -> Void
    let onSetCaptureDate: @MainActor @Sendable (Date) -> Void
    let onSetTagMembership: (Tag, Bool) -> Void
    let onSetAlbumMembership: (Folder, Bool) -> Void
    /// An edge-attached drawer owns its local heading; a floating native panel
    /// already owns a title bar and traffic-light close control.
    var showsHeader: Bool = true
    let onClose: () -> Void

    private let applyHint = String(localized: "inspectorBatchApplyHint", defaultValue: "修改将应用到所有已选素材。")

    var body: some View {
        // This inspector has several subviews that read the same aggregate.
        // Build it once for this render rather than repeating the selected
        // photos/tags/albums traversal for every field and menu label.
        let summary = BatchPhotoInfoSummary(
            photos: photos,
            metadataByPhotoID: metadataByPhotoID,
            albumIDsByPhotoID: albumIDsByPhotoID
        )
        let projectPaths = InspectorProjectPaths(folders: albums)
        return VStack(spacing: 0) {
            if showsHeader {
                header
                Rectangle().fill(Surface.WorkspaceLayer.rule).frame(height: 1).accessibilityHidden(true)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.sectionSpacing) {
                    InspectorSection(title: Copy.Panel.inspectorSectionAlbum) {
                        Text(applyHint)
                            .font(Typography.panelSupporting)
                            .foregroundStyle(Surface.textSecondary)
                        ratingMenu(summary: summary)
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                            Text(String(localized: "colorLabel", defaultValue: "色标"))
                                .font(Typography.panelFieldLabel)
                                .foregroundStyle(Surface.textSecondary)
                                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                            InspectorColorLabelMenu(
                                selection: summary.colorLabel, identifier: "batchPhotoInfoColorLabel",
                                onSet: onSetColorLabel)
                        }
                        membershipMenu(
                            title: Copy.Panel.inspectorLabelTags,
                            symbol: "tag",
                            summary: summary,
                            items: tags.map { tag in
                                BatchInspectorMenuItem(
                                    id: tag.id,
                                    title: tag.name,
                                    state: summary.tagState(for: tag),
                                    action: { shouldContain in onSetTagMembership(tag, shouldContain) }
                                )
                            }
                        )
                        membershipMenu(
                            title: Copy.Navigation.sidebarSectionAlbums,
                            symbol: "rectangle.stack",
                            summary: summary,
                            items: albums.map { album in
                                BatchInspectorMenuItem(
                                    id: album.id,
                                    title: projectPaths.path(for: album),
                                    state: summary.albumState(for: album),
                                    action: { shouldContain in onSetAlbumMembership(album, shouldContain) }
                                )
                            }
                        )
                    }

                    InspectorSection(title: Copy.Library.batchInfoSelectionSection, divided: true) {
                        if !showsHeader {
                            keyValueRow(Copy.Library.batchInfoSelectionCount, value: selectedMaterialCount)
                        }
                        keyValueRow(Copy.Panel.inspectorLabelFileSize, value: summary.totalSizeText)
                        if summary.showsDimensions {
                            keyValueRow(Copy.Panel.inspectorLabelDimensions, value: summary.dimensionsText)
                        }
                        dateEditor(summary: summary)
                        Text(summary.captureDateHint)
                            .font(Typography.panelSupporting)
                            .lineSpacing(Spacing.xxs)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .foregroundStyle(Surface.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(PhotosChromeRhythm.horizontalInset)
            }
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Library.batchInfoTitle)
        .accessibilityIdentifier("batchPhotoInfoInspector")
    }

    private var header: some View {
        HStack(spacing: Spacing.sm) {
            InspectorHeading(title: Copy.Library.batchInfoTitle) {
                Text(selectedMaterialCount).monospacedDigit()
            }
            Spacer(minLength: 0)
            InspectorCloseButton(
                label: Copy.Panel.inspectorCloseLabel, identifier: "batchPhotoInfoInspectorClose", action: onClose
            )
        }
        .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
        .padding(.vertical, Spacing.md)
    }

    private func ratingMenu(summary: BatchPhotoInfoSummary) -> some View {
        HStack(alignment: .center, spacing: Spacing.sm) {
            Text(Copy.Panel.inspectorLabelRating)
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            InspectorRatingControl(rating: summary.rating, identifier: "batchPhotoInfoRating", onSet: onSetRating)
        }
    }

    private func dateEditor(summary: BatchPhotoInfoSummary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(String(localized: "inspectorMaterialDate", defaultValue: "素材日期"))
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            DatePicker(
                String(localized: "inspectorMaterialDate", defaultValue: "素材日期"),
                selection: Binding(
                    get: {
                        summary.captureDate ?? photos.first.map {
                            metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt
                        } ?? .now
                    },
                    set: { onSetCaptureDate($0) }
                ),
                displayedComponents: [.date, .hourAndMinute]
            )
            .labelsHidden()
            .datePickerStyle(.field)
            .controlSize(.small)
            .accessibilityLabel(String(localized: "inspectorMaterialDate", defaultValue: "素材日期"))
            .accessibilityHint(applyHint + " " + summary.captureDateHint)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityIdentifier("batchPhotoInfoCaptureDate")
        }
    }

    private func membershipMenu(
        title: String,
        symbol: String,
        summary: BatchPhotoInfoSummary,
        items: [BatchInspectorMenuItem]
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(title)
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            membershipMenuControl(symbol: symbol, items: items)
                .inspectorMenuControl()
                .help(summaryText(for: items))
                .accessibilityLabel(title)
                .accessibilityValue(summaryText(for: items))
                .accessibilityIdentifier(
                    title == Copy.Panel.inspectorLabelTags ? "batchPhotoInfoTags" : "batchPhotoInfoAlbums")
        }
    }

    private func membershipMenuControl(symbol: String, items: [BatchInspectorMenuItem]) -> some View {
        Menu {
            if items.isEmpty {
                Text(Copy.Library.batchInfoNoItems)
            } else {
                ForEach(items) { item in
                    membershipMenuButton(for: item)
                }
            }
        } label: {
            Label(summaryText(for: items), systemImage: symbol)
                .font(Typography.panelFieldValue)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func membershipMenuButton(for item: BatchInspectorMenuItem) -> some View {
        Button {
            item.action(item.state.nextMembership)
        } label: {
            Label(item.title, systemImage: item.state.symbolName)
        }
        .accessibilityValue(item.state.accessibilityValue)
    }

    private func summaryText(for items: [BatchInspectorMenuItem]) -> String {
        let shared = items.filter { $0.state == .all }.map(\.title)
        if !shared.isEmpty {
            let value = shared.joined(separator: ", ")
            return items.contains(where: { $0.state == .some })
                ? value + " · " + Copy.Library.batchInfoMixedValue : value
        }
        return items.contains(where: { $0.state == .some })
            ? Copy.Library.batchInfoMixedValue : Copy.Library.batchInfoNoneValue
    }

    private var selectedMaterialCount: String {
        String.localizedStringWithFormat(
            String(localized: "inspectorSelectedMaterials", defaultValue: "已选 %lld 项素材"), photos.count)
    }

    @ViewBuilder
    private func keyValueRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            InspectorReadout(value: value)
        }
    }
}

private struct BatchInspectorMenuItem: Identifiable {
    let id: UUID
    let title: String
    let state: BatchPhotoInfoMembershipState
    let action: (Bool) -> Void
}

enum BatchPhotoInfoMembershipState: Equatable {
    case none, some, all

    // A mixed selection adds only missing memberships on the next click.
    var nextMembership: Bool { self != .all }

    var symbolName: String {
        switch self {
        case .none: "circle"
        case .some: "minus.circle"
        case .all: "checkmark.circle.fill"
        }
    }

    var accessibilityValue: String {
        switch self {
        case .none: Copy.Accessibility.accessibilityUnselected
        case .some: Copy.Library.batchInfoMixedValue
        case .all: Copy.Accessibility.accessibilitySelected
        }
    }
}

@MainActor
struct BatchPhotoInfoSummary: Equatable {
    let count: Int
    let rating: Int?
    let colorLabel: PhotoSelectionColorLabel
    let captureDate: Date?
    let showsDimensions: Bool
    let dimensionsText: String
    let totalSizeText: String
    let captureDateHint: String
    private let tagStates: [UUID: BatchPhotoInfoMembershipState]
    private let albumStates: [UUID: BatchPhotoInfoMembershipState]

    @MainActor
    init(
        photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot],
        albumIDsByPhotoID: [UUID: Set<UUID>]
    ) {
        count = photos.count
        rating = BatchRatingScope.commonRating(photos)
        colorLabel = PhotoSelectionColorLabel.from(photos.map(\.colorLabel))
        let dates = Set(photos.map { metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt })
        captureDate = dates.count == 1 ? dates.first : nil
        // Only image and video dimensions describe the source material;
        // document and audio preview sizes are not material dimensions.
        showsDimensions =
            !photos.isEmpty
            && photos.allSatisfy {
                PhotoInfoInspectorPresentation.showsImageMeasurements(for: $0.fileURL) && $0.width > 0 && $0.height > 0
            }
        if showsDimensions {
            let dimensions = Set(
                photos.map { photo in
                    Copy.Panel.imageDimensions(width: photo.width, height: photo.height)
                })
            dimensionsText = dimensions.count == 1 ? dimensions.first ?? "—" : Copy.Library.batchInfoMixedValue
        } else {
            dimensionsText = "—"
        }
        totalSizeText = FileSizeFormatter.format(photos.reduce(0) { $0 + $1.fileSize })
        let sources = Set(photos.map { metadataByPhotoID[$0.id]?.captureDateSource ?? .importTime })
        if captureDate == nil {
            captureDateHint = Copy.Library.batchInfoApplyDateHint
        } else if sources.count > 1 {
            captureDateHint = String(localized: "inspectorBatchDateMixedSources", defaultValue: "日期来源不同。")
        } else {
            let provenance = PhotoInfoInspectorPresentation.dateSourceDescription(sources.first)
            captureDateHint = provenance + " · " + Copy.Library.batchInfoSharedDateHint
        }

        let photoCount = max(1, photos.count)
        // Count each selected relationship once. The previous formulation
        // scanned every selected photo for every present tag and every album,
        // which made a large selection noticeably more expensive whenever a
        // SwiftUI state update refreshed this inspector.
        var tagMembershipCounts: [UUID: Int] = [:]
        var albumMembershipCounts: [UUID: Int] = [:]
        for photo in photos {
            for tag in photo.tags {
                tagMembershipCounts[tag.id, default: 0] += 1
            }
            for albumID in albumIDsByPhotoID[photo.id] ?? [] {
                albumMembershipCounts[albumID, default: 0] += 1
            }
        }
        tagStates = Dictionary(
            uniqueKeysWithValues: tagMembershipCounts.map { id, count in
                (id, Self.state(count, total: photoCount))
            })
        albumStates = Dictionary(
            uniqueKeysWithValues: albumMembershipCounts.map { id, count in
                (id, Self.state(count, total: photoCount))
            })
    }

    var ratingText: String {
        guard let rating else { return Copy.Library.batchInfoMixedValue }
        return rating == 0 ? Copy.Feedback.detailNoRating : Copy.Navigation.ratingStars(rating)
    }

    func tagState(for tag: Tag) -> BatchPhotoInfoMembershipState {
        tagStates[tag.id] ?? .none
    }

    func albumState(for album: Folder) -> BatchPhotoInfoMembershipState {
        albumStates[album.id] ?? .none
    }

    private static func state(_ membershipCount: Int, total: Int) -> BatchPhotoInfoMembershipState {
        switch membershipCount {
        case 0: .none
        case total: .all
        default: .some
        }
    }
}
