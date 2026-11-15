import SwiftUI

struct ActiveFiltersBar: View {
    private enum Layout {
        /// User-created album and tag names are unbounded. Keep one token
        /// from visually consuming the entire context bar while leaving the
        /// complete name available through its help text and accessibility
        /// label.
        static let chipMaximumWidth: CGFloat = 180
    }

    @Binding var filterState: FilterState
    let folders: [Folder]
    let tags: [Tag]
    let onCreateSmartFolder: () -> Void
    var showsDivider = true

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Text(Copy.activeFiltersTitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            filterChips

            // Treat contextual actions as one compact toolbar group. The
            // flexible chip scroller yields its width first, so narrow
            // windows retain both the next step and the reset action instead
            // of visually colliding with a long filter name.
            HStack(spacing: Spacing.sm) {
                Button(action: onCreateSmartFolder) {
                    Label(Copy.a11yCreateSmartFolder, systemImage: "folder.badge.plus")
                }
                .buttonStyle(.borderless)
                .controlSize(.small)
                // The active filters themselves need the flexible width.
                // Follow the native toolbar convention for this secondary
                // creation action while retaining its complete VoiceOver
                // label and help text.
                .labelStyle(.iconOnly)
                .help(Copy.a11yCreateSmartFolder)
                .accessibilityIdentifier("activeFiltersCreateSmartFolder")
                .accessibilityLabel(Copy.a11yCreateSmartFolder)

                Divider()
                    .frame(height: 16)

                Button(Copy.activeFiltersClear) {
                    filterState.removeAll()
                }
                .buttonStyle(.borderless)
                .controlSize(.small)
                .help(Copy.activeFiltersClearAllTooltip)
                .accessibilityIdentifier("activeFiltersClearAll")
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: PhotosChromeRhythm.compactContextBarMinimumHeight)
        .background(.bar)
        .overlay(alignment: .bottom) {
            if showsDivider { Divider() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("activeFiltersBar")
    }

    private var folderFilters: [(id: UUID, title: String)] {
        folders
            .filter { filterState.folders.contains($0.id) }
            .map { ($0.id, $0.name) }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                ForEach(folderFilters, id: \.id) { item in
                    filterChip(item.title) {
                        filterState.remove(.folder(item.id))
                    }
                }
                ForEach(tagFilters, id: \.id) { item in
                    filterChip(item.title) {
                        filterState.remove(.tag(item.id))
                    }
                }
                ForEach(shapeFilters, id: \.shape) { item in
                    filterChip(item.title) {
                        filterState.remove(.shape(item.shape))
                    }
                }
                if filterState.minRating > 0 {
                    filterChip(Copy.filterPopoverMinRating(filterState.minRating)) {
                        filterState.remove(.rating)
                    }
                }
                if filterState.favoritesOnly {
                    filterChip(Copy.sidebarFavorites) {
                        filterState.remove(.favorite)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .layoutPriority(-1)
    }

    private var tagFilters: [(id: UUID, title: String)] {
        tags
            .filter { filterState.tags.contains($0.id) }
            .map { ($0.id, "#\($0.name)") }
    }

    private var shapeFilters: [(shape: PhotoShape, title: String)] {
        PhotoShape.allCases.compactMap { shape in
            guard filterState.shapes.contains(shape) else { return nil }
            return (shape, shapeTitle(shape))
        }
    }

    private func shapeTitle(_ shape: PhotoShape) -> String {
        switch shape {
        case .landscape: Copy.shapeLandscape
        case .portrait: Copy.shapePortrait
        case .square: Copy.shapeSquare
        @unknown default: Copy.shapeOther
        }
    }

    private func filterChip(_ title: String, onRemove: @escaping () -> Void) -> some View {
        Button(action: onRemove) {
            HStack(spacing: Spacing.xxs) {
                Text(title)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
            }
            .frame(maxWidth: Layout.chipMaximumWidth)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xxs)
            .background(.quaternary, in: Capsule())
        }
        .buttonStyle(.plain)
        .help(Copy.activeFiltersRemoveFilterTooltip)
        .accessibilityLabel("\(title), \(Copy.activeFiltersRemoveFilterTooltip)")
    }
}
