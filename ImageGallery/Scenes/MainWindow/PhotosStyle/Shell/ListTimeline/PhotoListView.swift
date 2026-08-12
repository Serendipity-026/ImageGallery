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
    let onDoubleTap: (Photo) -> Void

    @FocusState private var isTableFocused: Bool

    var body: some View {
        Table(photos, selection: tableSelection) {
            TableColumn(Copy.tableColumnPhoto) { photo in
                HStack(spacing: Spacing.sm) {
                    PhotoTableThumbnail(photo: photo)
                    HighlightedText(text: photo.filename, query: searchText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { onDoubleTap(photo) }
                .accessibilityLabel(
                    Copy.accessibilityPhotoLabel(
                        photo.filename,
                        rating: photo.rating,
                        selected: selection.contains(photo.id)
                    )
                )
                .accessibilityHint(Copy.a11yOpenPhotoHint)
            }
            .width(min: LayoutMetrics.tableNameColumnMin, ideal: LayoutMetrics.tableNameColumnIdeal)

            TableColumn(Copy.tableColumnDimensions) { photo in
                Text(Copy.imageDimensions(width: photo.width, height: photo.height))
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
            }
            .width(LayoutMetrics.tableDimensionsColumn)

            TableColumn(Copy.tableColumnSize) { photo in
                Text(FileSizeFormatter.format(photo.fileSize))
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
            }
            .width(LayoutMetrics.tableSizeColumn)

            TableColumn(Copy.tableColumnImportedAt) { photo in
                Text(DateFormatters.listDateTime.string(
                    from: metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
                ))
                    .font(Typography.captionMono)
                    .foregroundStyle(Surface.textSecondary)
            }
            .width(LayoutMetrics.tableDateColumn)

            TableColumn(Copy.tableColumnRating) { photo in
                if photo.rating > 0 {
                    Label("\(photo.rating)", systemImage: "star.fill")
                        .font(Typography.caption)
                        .foregroundStyle(Surface.ratingFilled)
                        .accessibilityLabel(Copy.ratingStarsAccessibility(photo.rating))
                } else {
                    Text("—")
                        .foregroundStyle(Surface.textTertiary)
                        .accessibilityLabel(Copy.detailNoRating)
                }
            }
            .width(LayoutMetrics.tableRatingColumn)
        }
        .tableStyle(.inset)
        .focused($isTableFocused)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yPhotoList)
        .accessibilityValue(Copy.a11yGridPhotoCount(photos.count))
        .onKeyPress(.return) {
            guard let id = selection.singleSelectedID,
                  let photo = photos.first(where: { $0.id == id })
            else { return .ignored }
            onDoubleTap(photo)
            return .handled
        }
    }

    private var tableSelection: Binding<Set<UUID>> {
        Binding(
            get: { selection.selectedIDs },
            set: { selectedIDs in
                selection = PhotoTableSelection.state(from: selectedIDs, previous: selection)
            }
        )
    }
}

private struct PhotoTableThumbnail: View {
    let photo: Photo

    @State private var image: NSImage?

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: Radius.thumb, style: .continuous)
                    .fill(Surface.thumbnailPlaceholder)
                    .overlay {
                        Image(systemName: IconNames.photo)
                            .foregroundStyle(Surface.textSecondary)
                            .font(Typography.caption)
                    }
            }
        }
        .frame(width: LayoutMetrics.tableThumbnail, height: LayoutMetrics.tableThumbnail)
        .clipShape(RoundedRectangle(cornerRadius: Radius.thumb, style: .continuous))
        .accessibilityHidden(true)
        .task(id: photo.id) {
            image = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: LayoutMetrics.tableThumbnail * 2
            )
        }
    }
}
