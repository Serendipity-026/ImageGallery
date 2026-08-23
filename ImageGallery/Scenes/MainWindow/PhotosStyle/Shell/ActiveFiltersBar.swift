import SwiftUI

struct ActiveFiltersBar: View {
    @Binding var filterState: FilterState
    let folders: [Folder]
    let tags: [Tag]

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Text(Copy.activeFiltersTitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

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

            Button(Copy.activeFiltersClear) {
                filterState.removeAll()
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
            .help(Copy.activeFiltersClearAllTooltip)
            .accessibilityIdentifier("activeFiltersClearAll")
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.xs)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("activeFiltersBar")
    }

    private var folderFilters: [(id: UUID, title: String)] {
        folders
            .filter { filterState.folders.contains($0.id) }
            .map { ($0.id, $0.name) }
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
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xxs)
            .background(.quaternary, in: Capsule())
        }
        .buttonStyle(.plain)
        .help(Copy.activeFiltersRemoveFilterTooltip)
        .accessibilityLabel("\(title), \(Copy.activeFiltersRemoveFilterTooltip)")
    }
}
