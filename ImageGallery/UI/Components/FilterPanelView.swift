import SwiftUI

/// SwiftUI filter panel for folder, tag, shape, rating, and favorite filters.
struct FilterPanelView: View {
    @Binding var filterState: FilterState
    let folders: [Folder]
    let tags: [Tag]
    let onCreateSmartFolder: () -> Void
    let onClose: () -> Void

    private var panelHeight: CGFloat {
        let base = min(CGFloat(52 + folders.count * 24 + tags.count * 24 + 150), 340)
        return filterState.isActive ? min(base + 76, 420) : base
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            titleBar
            Divider()
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    if filterState.isActive {
                        activeFiltersSection
                    }
                    foldersSection
                    tagsSection
                    shapesSection
                    favoritesSection
                    ratingSection
                }
            }
            // Keep the native scroll rail out of short filter lists, then
            // reveal it when additional folders or tags exceed the popover's
            // readable measure.
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: 240, height: panelHeight)

            if filterState.isActive {
                Button {
                    onCreateSmartFolder()
                } label: {
                    Label(Copy.a11yCreateSmartFolder, systemImage: "folder.badge.plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(Copy.a11yCreateSmartFolder)
                .accessibilityIdentifier("activeFiltersCreateSmartFolder")
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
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
                Button(Copy.activeFiltersClear) { filterState.removeAll() }
                    // Clearing is a reversible panel action, not a web link.
                    // Use the same compact system control language as Done
                    // and other reset affordances throughout the app.
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(Copy.activeFiltersClearAllTooltip)
                    .accessibilityIdentifier("activeFiltersClearAll")
            }
            Button(Copy.done, action: onClose)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.bottom, Spacing.xs)
    }

    private var activeFiltersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(Copy.activeFiltersTitle)
                .font(Typography.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.xs) {
                    ForEach(activeChips) { chip in
                        Button {
                            filterState.remove(chip.dimension)
                        } label: {
                            HStack(spacing: Spacing.xxs) {
                                Text(chip.title)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Image(systemName: "xmark")
                                    .font(Typography.caption2.weight(.semibold))
                            }
                            .frame(maxWidth: 180)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, Spacing.xxs)
                            .background(.quaternary, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .controlSize(.small)
                        .help(Copy.activeFiltersRemoveFilterTooltip)
                        .accessibilityLabel("\(chip.title), \(Copy.activeFiltersRemoveFilterTooltip)")
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var activeChips: [FilterChip] {
        var chips: [FilterChip] = []
        for folder in folders where filterState.folders.contains(folder.id) {
            chips.append(
                FilterChip(
                    id: "folder-\(folder.id.uuidString)",
                    title: folder.name,
                    dimension: .folder(folder.id)
                )
            )
        }
        for tag in tags where filterState.tags.contains(tag.id) {
            chips.append(
                FilterChip(
                    id: "tag-\(tag.id.uuidString)",
                    title: "#\(tag.name)",
                    dimension: .tag(tag.id)
                )
            )
        }
        for shape in PhotoShape.allCases where filterState.shapes.contains(shape) {
            chips.append(
                FilterChip(
                    id: "shape-\(String(describing: shape))",
                    title: photoShapeName(shape),
                    dimension: .shape(shape)
                )
            )
        }
        if filterState.minRating > 0 {
            chips.append(
                FilterChip(
                    id: "rating",
                    title: Copy.filterPopoverMinRating(filterState.minRating),
                    dimension: .rating
                )
            )
        }
        if filterState.favoritesOnly {
            chips.append(
                FilterChip(
                    id: "favorite",
                    title: Copy.sidebarFavorites,
                    dimension: .favorite
                )
            )
        }
        return chips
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
                .accessibilityLabel(Copy.filterShowAllRatings)
                .accessibilityAddTraits(filterState.minRating == 0 ? .isSelected : [])

                ForEach(1..<6, id: \.self) { rating in
                    Button {
                        filterState.minRating = filterState.minRating == rating ? 0 : rating
                    } label: {
                        Image(systemName: rating <= filterState.minRating ? IconNames.starFill : "star")
                            .foregroundStyle(rating <= filterState.minRating ? .yellow : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(Copy.filterShowMinimumRating(rating))
                    .accessibilityLabel(Copy.filterShowMinimumRating(rating))
                    .accessibilityAddTraits(filterState.minRating == rating ? .isSelected : [])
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

private struct FilterChip: Identifiable {
    let id: String
    let title: String
    let dimension: FilterState.Dimension
}
