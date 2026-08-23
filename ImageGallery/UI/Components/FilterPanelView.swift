import SwiftUI

/// SwiftUI filter panel for folder, tag, shape, rating, and favorite filters.
struct FilterPanelView: View {
    @Binding var filterState: FilterState
    let folders: [Folder]
    let tags: [Tag]
    let onClose: () -> Void

    private var panelHeight: CGFloat {
        min(CGFloat(52 + folders.count * 24 + tags.count * 24 + 150), 340)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            titleBar
            Divider()
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    foldersSection
                    tagsSection
                    shapesSection
                    favoritesSection
                    ratingSection
                }
            }
            .frame(width: 240, height: panelHeight)
        }
        .padding(PopoverMetrics.padding)
        .frame(width: 270)
        .accessibilityLabel(Copy.a11yFilterPanel)
    }

    private var titleBar: some View {
        HStack {
            Text(Copy.filter).font(Typography.headline)
            Spacer()
            if filterState.isActive {
                Button(Copy.filterPopoverClear) { filterState.removeAll() }
                    .buttonStyle(.link).controlSize(.small)
            }
            Button(Copy.done, action: onClose)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.bottom, Spacing.xs)
    }

    private var foldersSection: some View {
        Group {
            if !folders.isEmpty {
                sectionHeader(Copy.filterCategoryFolder)
                ForEach(folders) { folder in
                    filterRow(folder.name, isSelected: filterState.folders.contains(folder.id)) { on in
                        if on { filterState.folders.insert(folder.id) }
                        else { filterState.folders.remove(folder.id) }
                    }
                }
                Divider()
            }
        }
    }

    private var tagsSection: some View {
        Group {
            if !tags.isEmpty {
                sectionHeader(Copy.tagLabel)
                ForEach(tags) { tag in
                    filterRow(tag.name, isSelected: filterState.tags.contains(tag.id)) { on in
                        if on { filterState.tags.insert(tag.id) }
                        else { filterState.tags.remove(tag.id) }
                    }
                }
                Divider()
            }
        }
    }

    private var shapesSection: some View {
        Group {
            sectionHeader(Copy.filterCategoryShape)
            ForEach(PhotoShape.allCases) { shape in
                filterRow(photoShapeName(shape), isSelected: filterState.shapes.contains(shape)) { on in
                    if on { filterState.shapes.insert(shape) }
                    else { filterState.shapes.remove(shape) }
                }
            }
            Divider()
        }
    }

    private var ratingSection: some View {
        Group {
            sectionHeader(Copy.filterMinimumRating)
            HStack(spacing: Spacing.xs) {
                Button {
                    filterState.minRating = 0
                } label: {
                    Text(Copy.ratingAny)
                        .font(Typography.caption)
                        .foregroundStyle(filterState.minRating == 0 ? Color.accentColor : .secondary)
                }
                .buttonStyle(.plain)
                .help(Copy.filterShowAllRatings)

                ForEach(1..<6, id: \.self) { rating in
                    Button {
                        filterState.minRating = filterState.minRating == rating ? 0 : rating
                    } label: {
                        Image(systemName: rating <= filterState.minRating ? IconNames.starFill : "star")
                            .foregroundStyle(rating <= filterState.minRating ? .yellow : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(Copy.filterShowMinimumRating(rating))
                }
            }
        }
    }

    private var favoritesSection: some View {
        Group {
            sectionHeader(Copy.sidebarFavorites)
            filterRow(Copy.sidebarFavorites, isSelected: filterState.favoritesOnly) { on in
                filterState.favoritesOnly = on
            }
            Divider()
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title).font(Typography.subheadline.weight(.semibold)).foregroundStyle(.secondary)
    }

    private func photoShapeName(_ shape: PhotoShape) -> String {
        switch shape {
        case .landscape: return Copy.shapeLandscape
        case .portrait: return Copy.shapePortrait
        case .square: return Copy.shapeSquare
        @unknown default: return Copy.shapeOther
        }
    }

    private func filterRow(_ title: String, isSelected: Bool, onToggle: @escaping (Bool) -> Void) -> some View {
        Toggle(
            isOn: Binding(
                get: { isSelected },
                set: { onToggle($0) }
            )
        ) {
            Text(title)
                .font(Typography.body)
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .frame(height: 24)
    }
}
