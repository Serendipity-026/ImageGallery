import SwiftUI

/// SwiftUI filter panel for folder, tag, shape, and rating filters.
struct FilterPanelView: View {
    @Binding var filterState: FilterState
    let folders: [Folder]
    let tags: [Tag]
    let onCreateSmartFolder: () -> Void
    let onClose: () -> Void
    var isSidebar: Bool = false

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
                    ratingSection
                }
            }
            // Keep the native scroll rail out of short filter lists, then
            // reveal it when additional folders or tags exceed the popover's
            // readable measure.
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity, maxHeight: isSidebar ? .infinity : panelHeight)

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
        .padding(.horizontal, isSidebar ? Spacing.lg : PopoverMetrics.padding)
        .padding(.vertical, isSidebar ? Spacing.md : PopoverMetrics.padding)
        .frame(minWidth: 250, maxWidth: isSidebar ? .infinity : 270, maxHeight: isSidebar ? .infinity : nil, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yFilterPanel)
        .accessibilityIdentifier("libraryFilterInspector")
    }

    private var titleBar: some View {
        HStack {
            Text(Copy.filter).font(Typography.headline)
            Spacer()
            if filterState.isActive {
                Button {
                    filterState.removeAll()
                } label: {
                    Text(Copy.activeFiltersClear)
                        .font(Typography.supportingText.weight(.medium))
                        .foregroundStyle(Surface.textSecondary)
                        .padding(.horizontal, Spacing.xxs)
                        .frame(minHeight: 24)
                        .contentShape(Rectangle())
                }
                // Clear is a tertiary, reversible action. Keeping it plain
                // leaves Done as the only bordered control in the panel header.
                .buttonStyle(.plain)
                .help(Copy.activeFiltersClearAllTooltip)
                .accessibilityIdentifier("activeFiltersClearAll")
            }
            Button(Copy.done, action: onClose)
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .tint(InkPalette.link)
        }
        .padding(.bottom, Spacing.xs)
    }

    private var activeFiltersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(Copy.activeFiltersTitle)
                .font(Typography.panelSectionTitle)
                .foregroundStyle(Surface.textSecondary)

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
                        // 强调色在浅色面板上只有 3.65:1，当正文不合格；选中态用墨色。
                        .foregroundStyle(filterState.minRating == 0 ? Surface.textPrimary : .secondary)
                        .frame(minHeight: 24)
                        .contentShape(Rectangle())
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
                            // 已评星级与网格/列表统一为墨色实心星：黄星配浅画布只有 1.38:1。
                            .foregroundStyle(rating <= filterState.minRating ? Surface.textPrimary : .secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(Copy.filterShowMinimumRating(rating))
                    .accessibilityLabel(Copy.filterShowMinimumRating(rating))
                    .accessibilityAddTraits(filterState.minRating == rating ? .isSelected : [])
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title).font(Typography.panelSectionTitle).foregroundStyle(Surface.textSecondary)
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
