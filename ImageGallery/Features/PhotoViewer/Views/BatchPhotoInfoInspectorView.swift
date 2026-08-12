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
    let onSetCaptureDate: @MainActor @Sendable (Date) -> Void
    let onSetTagMembership: (Tag, Bool) -> Void
    let onSetAlbumMembership: (Folder, Bool) -> Void
    let onClose: () -> Void

    private var summary: BatchPhotoInfoSummary {
        BatchPhotoInfoSummary(
            photos: photos,
            metadataByPhotoID: metadataByPhotoID,
            albums: albums,
            albumIDsByPhotoID: albumIDsByPhotoID
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.sectionSpacing) {
                    inspectorSection(title: Copy.batchInfoSelectionSection) {
                        keyValueRow(Copy.batchInfoSelectionCount, value: Copy.selectedCount(photos.count))
                        keyValueRow(Copy.inspectorLabelDimensions, value: summary.dimensionsText)
                        keyValueRow(Copy.inspectorLabelFileSize, value: summary.totalSizeText)
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionAlbum) {
                        membershipMenu(
                            title: Copy.inspectorLabelTags,
                            symbol: "tag",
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
                            items: albums.map { album in
                                BatchInspectorMenuItem(
                                    id: album.id,
                                    title: album.name,
                                    state: summary.albumState(for: album),
                                    action: { shouldContain in onSetAlbumMembership(album, shouldContain) }
                                )
                            }
                        )
                        ratingMenu
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionBasic) {
                        dateEditor
                        Text(summary.captureDateHint)
                            .font(PhotoInfoInspectorTypography.fieldLabel)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Spacing.md)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.batchInfoTitle)
        .accessibilityIdentifier("batchPhotoInfoInspector")
    }

    private var header: some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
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
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.inspectorCloseLabel)
            .accessibilityIdentifier("batchPhotoInfoInspectorClose")
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
    }

    private var ratingMenu: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(Copy.inspectorLabelRating)
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(.secondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            Menu {
                ForEach(0...5, id: \.self) { rating in
                    Button {
                        onSetRating(rating)
                    } label: {
                        Label(
                            rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating),
                            systemImage: summary.rating == rating ? "checkmark" : ""
                        )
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

    private var dateEditor: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(Copy.inspectorLabelTakenAt)
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(.secondary)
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
        items: [BatchInspectorMenuItem]
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(title)
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(.secondary)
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
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func keyValueRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(PhotoInfoInspectorTypography.fieldLabel)
                .foregroundStyle(.secondary)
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
        albums: [Folder],
        albumIDsByPhotoID: [UUID: Set<UUID>]
    ) {
        count = photos.count
        let ratings = Set(photos.map(\.rating))
        rating = ratings.count == 1 ? ratings.first : nil
        let dates = Set(photos.map { metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt })
        captureDate = dates.count == 1 ? dates.first : nil
        let dimensions = Set(photos.map { Copy.imageDimensions(width: $0.width, height: $0.height) })
        dimensionsText = dimensions.count == 1 ? dimensions.first ?? "—" : Copy.batchInfoMixedValue
        totalSizeText = ByteCountFormatter.string(
            fromByteCount: photos.reduce(0) { $0 + $1.fileSize },
            countStyle: .file
        )
        captureDateHint = captureDate == nil ? Copy.batchInfoApplyDateHint : Copy.batchInfoSharedDateHint

        let photoCount = max(1, photos.count)
        let tagIDs = Set(photos.flatMap { $0.tags.map(\.id) })
        tagStates = Dictionary(uniqueKeysWithValues: tagIDs.map { tagID in
            let membershipCount = photos.filter { $0.tags.contains(where: { $0.id == tagID }) }.count
            return (tagID, Self.state(membershipCount, total: photoCount))
        })
        albumStates = Dictionary(uniqueKeysWithValues: albums.map { album in
            let membershipCount = photos.filter { albumIDsByPhotoID[$0.id]?.contains(album.id) == true }.count
            return (album.id, Self.state(membershipCount, total: photoCount))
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
