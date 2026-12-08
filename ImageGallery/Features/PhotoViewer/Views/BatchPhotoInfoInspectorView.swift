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
                Divider()
            }

            ScrollView {
                VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.sectionSpacing) {
                    inspectorSection(title: Copy.inspectorSectionAlbum) {
                        Text(String(localized: "inspectorBatchApplyHint", defaultValue: "修改将应用到所有已选素材。"))
                            .font(Typography.panelSupporting)
                            .foregroundStyle(Surface.textSecondary)
                        ratingMenu(summary: summary)
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                            Text(String(localized: "colorLabel", defaultValue: "色标"))
                                .font(Typography.panelFieldLabel)
                                .foregroundStyle(Surface.textSecondary)
                                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                            InspectorColorLabelMenu(selection: summary.colorLabel, identifier: "batchPhotoInfoColorLabel", onSet: onSetColorLabel)
                        }
                        membershipMenu(
                            title: Copy.inspectorLabelTags,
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
                            title: Copy.addToAlbum,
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

                    inspectorSection(title: Copy.batchInfoSelectionSection) {
                        if !showsHeader {
                            keyValueRow(Copy.batchInfoSelectionCount, value: selectedMaterialCount)
                        }
                        if summary.showsDimensions {
                            keyValueRow(Copy.inspectorLabelDimensions, value: summary.dimensionsText)
                        }
                        keyValueRow(Copy.inspectorLabelFileSize, value: summary.totalSizeText)
                    }

                    inspectorSection(title: Copy.inspectorSectionBasic) {
                        dateEditor(summary: summary)
                        Text(summary.captureDateHint)
                            .font(Typography.panelSupporting)
                            .foregroundStyle(Surface.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Spacing.md)
            }
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.batchInfoTitle)
        .accessibilityIdentifier("batchPhotoInfoInspector")
    }

    private var header: some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(Copy.batchInfoTitle)
                    .font(Typography.panelTitle)
                Text(selectedMaterialCount)
                    .font(Typography.panelSupporting.monospacedDigit())
                    .foregroundStyle(Surface.textSecondary)
            }
            Spacer()
            Button(action: onClose) {
                Image(systemName: IconNames.xmark)
                    .font(Typography.caption2)
                    .foregroundStyle(Surface.textSecondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Copy.inspectorCloseLabel)
            .accessibilityLabel(Copy.inspectorCloseLabel)
            .accessibilityIdentifier("batchPhotoInfoInspectorClose")
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
    }

    private func ratingMenu(summary: BatchPhotoInfoSummary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(Copy.inspectorLabelRating)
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
                    get: { summary.captureDate ?? photos.first.map { metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt } ?? .now },
                    set: onSetCaptureDate
                ),
                displayedComponents: [.date, .hourAndMinute]
            )
            .labelsHidden()
            .datePickerStyle(.field)
            .controlSize(.small)
            .accessibilityLabel(String(localized: "inspectorMaterialDate", defaultValue: "素材日期"))
            .accessibilityHint(summary.captureDateHint)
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
            Menu {
                if items.isEmpty {
                    Text(Copy.batchInfoNoItems)
                } else {
                    ForEach(items) { item in
                        Button {
                            item.action(item.state != .all)
                        } label: {
                            Label(item.title, systemImage: item.state.symbolName)
                        }
                    }
                }
            } label: {
                Label(summaryText(for: items), systemImage: symbol)
                    .font(Typography.panelFieldValue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .help(summaryText(for: items))
            .accessibilityLabel(title)
            .accessibilityValue(summaryText(for: items))
            .accessibilityIdentifier(title == Copy.inspectorLabelTags ? "batchPhotoInfoTags" : "batchPhotoInfoAlbums")
        }
    }

    private func summaryText(for items: [BatchInspectorMenuItem]) -> String {
        let shared = items.filter { $0.state == .all }.map(\.title)
        if !shared.isEmpty {
            let value = shared.joined(separator: ", ")
            return items.contains(where: { $0.state == .some }) ? value + " · " + Copy.batchInfoMixedValue : value
        }
        return items.contains(where: { $0.state == .some }) ? Copy.batchInfoMixedValue : Copy.batchInfoNoneValue
    }

    private var selectedMaterialCount: String {
        String.localizedStringWithFormat(String(localized: "inspectorSelectedMaterials", defaultValue: "已选 %lld 项素材"), photos.count)
    }

    @ViewBuilder
    private func inspectorSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.rowSpacing) {
            Text(title)
                .font(Typography.panelGroupTitle)
                .foregroundStyle(Surface.textSecondary)
            content()
        }
    }

    private func keyValueRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            Text(value)
                .font(Typography.panelFieldValue)
                .frame(maxWidth: .infinity, alignment: .leading)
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
        var symbolName: String {
            switch self {
            case .none: "circle"
            case .some: "minus.circle"
            case .all: "checkmark.circle.fill"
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
        let ratings = Set(photos.map(\.rating))
        rating = ratings.count == 1 ? ratings.first : nil
        colorLabel = PhotoSelectionColorLabel.from(photos.map(\.colorLabel))
        let dates = Set(photos.map { metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt })
        captureDate = dates.count == 1 ? dates.first : nil
        // Only image and video dimensions describe the source material;
        // document and audio preview sizes are not material dimensions.
        let dimensionEligibility = photos.map { PhotoInfoInspectorPresentation.showsImageMeasurements(for: $0.fileURL) }
        showsDimensions = dimensionEligibility.contains(true)
        let dimensions = Set(photos.map { photo in
            PhotoInfoInspectorPresentation.showsImageMeasurements(for: photo.fileURL) && photo.width > 0 && photo.height > 0
                ? Copy.imageDimensions(width: photo.width, height: photo.height)
                : "—"
        })
        dimensionsText = dimensionEligibility.contains(true) && dimensionEligibility.contains(false)
            ? Copy.batchInfoMixedValue
            : (dimensions.count == 1 ? dimensions.first ?? "—" : Copy.batchInfoMixedValue)
        totalSizeText = ByteCountFormatter.string(
            fromByteCount: photos.reduce(0) { $0 + $1.fileSize },
            countStyle: .file
        )
        let sources = Set(photos.map { metadataByPhotoID[$0.id]?.captureDateSource ?? .importTime })
        if captureDate == nil {
            captureDateHint = Copy.batchInfoApplyDateHint
        } else if sources.count > 1 {
            captureDateHint = String(localized: "inspectorBatchDateMixedSources", defaultValue: "日期来源不同；修改将应用到所有已选素材。")
        } else {
            let provenance = PhotoInfoInspectorPresentation.dateSourceDescription(sources.first)
            captureDateHint = provenance + " · " + Copy.batchInfoSharedDateHint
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
        tagStates = Dictionary(uniqueKeysWithValues: tagMembershipCounts.map { id, count in
            (id, Self.state(count, total: photoCount))
        })
        albumStates = Dictionary(uniqueKeysWithValues: albumMembershipCounts.map { id, count in
            (id, Self.state(count, total: photoCount))
        })
    }

    var ratingText: String {
        guard let rating else { return Copy.batchInfoMixedValue }
        return rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating)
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
