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
        VStack(spacing: 0) {
            if showsHeader {
                header
                Divider()
            }

            ScrollView {
                VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.sectionSpacing) {
                    inspectorSection(title: Copy.batchInfoSelectionSection) {
                        // The attached drawer already states the selection in
                        // its header. A detached native panel has no subtitle,
                        // so retain the count in its first content section.
                        if !showsHeader {
                            keyValueRow(Copy.batchInfoSelectionCount, value: Copy.selectedCount(photos.count))
                        }
                        keyValueRow(Copy.inspectorLabelDimensions, value: summary.dimensionsText)
                        keyValueRow(Copy.inspectorLabelFileSize, value: summary.totalSizeText)
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionAlbum) {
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
                                    title: album.name,
                                    state: summary.albumState(for: album),
                                    action: { shouldContain in onSetAlbumMembership(album, shouldContain) }
                                )
                            }
                        )
                        ratingMenu(summary: summary)
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                            Text(String(localized: "colorLabel", defaultValue: "色标"))
                                .font(PhotoInfoInspectorTypography.fieldLabel)
                                .foregroundStyle(Surface.textSecondary)
                                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                            InspectorColorLabelMenu(selection: summary.colorLabel, identifier: "batchPhotoInfoColorLabel", onSet: onSetColorLabel)
                        }
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionBasic) {
                        dateEditor(summary: summary)
                        Text(summary.captureDateHint)
                            .font(PhotoInfoInspectorTypography.fieldLabel)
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
                    .font(PhotoInfoInspectorTypography.headerTitle)
                Text(Copy.selectedCount(photos.count))
                    .font(Typography.captionMono)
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
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            Menu {
                ForEach(0...5, id: \.self) { rating in
                    Button {
                        onSetRating(rating)
                    } label: {
                        if summary.rating == rating {
                            Label(rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating), systemImage: "checkmark")
                        } else {
                            Text(rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating))
                        }
                    }
                }
            } label: {
                Text(summary.ratingText)
                    .font(PhotoInfoInspectorTypography.fieldValue)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .accessibilityIdentifier("batchPhotoInfoRating")
        }
    }

    private func dateEditor(summary: BatchPhotoInfoSummary) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(Copy.inspectorLabelTakenAt)
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            DatePicker(
                Copy.inspectorLabelTakenAt,
                selection: Binding(
                    get: { summary.captureDate ?? photos.first.map { metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt } ?? .now },
                    set: onSetCaptureDate
                ),
                displayedComponents: [.date, .hourAndMinute]
            )
            .labelsHidden()
            .datePickerStyle(.field)
            .controlSize(.small)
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
                .font(PhotoInfoInspectorTypography.fieldLabel)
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
                    .font(PhotoInfoInspectorTypography.fieldValue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .accessibilityIdentifier(title == Copy.inspectorLabelTags ? "batchPhotoInfoTags" : "batchPhotoInfoAlbums")
        }
    }

    private func summaryText(for items: [BatchInspectorMenuItem]) -> String {
        let shared = items.filter { $0.state == .all }.map(\.title)
        if !shared.isEmpty { return shared.joined(separator: ", ") }
        return items.contains(where: { $0.state == .some }) ? Copy.batchInfoMixedValue : Copy.batchInfoNoneValue
    }

    @ViewBuilder
    private func inspectorSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.rowSpacing) {
            Text(title)
                .font(PhotoInfoInspectorTypography.sectionTitle)
                .foregroundStyle(Surface.textSecondary)
            content()
        }
    }

    private func keyValueRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            Text(value)
                .font(PhotoInfoInspectorTypography.fieldValue)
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
        // Pixel-less media would read "0 × 0"; show the same placeholder the
        // single-photo inspector uses instead.
        let dimensions = Set(photos.map { photo in
            photo.width > 0 && photo.height > 0
                ? Copy.imageDimensions(width: photo.width, height: photo.height)
                : "—"
        })
        dimensionsText = dimensions.count == 1 ? dimensions.first ?? "—" : Copy.batchInfoMixedValue
        totalSizeText = ByteCountFormatter.string(
            fromByteCount: photos.reduce(0) { $0 + $1.fileSize },
            countStyle: .file
        )
        captureDateHint = captureDate == nil ? Copy.batchInfoApplyDateHint : Copy.batchInfoSharedDateHint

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
