import SwiftUI

/// SwiftUI filter panel for media kind, size, tags, color labels and rating.
struct FilterPanelView: View {
    @Binding var filterState: FilterState
    let folders: [Folder]
    let tags: [Tag]
    let onCreateSmartFolder: () -> Void
    let onClose: () -> Void
    var scopeTitle: String = ""
    var resultCount: Int? = nil
    var isSearchUpdating: Bool = false
    var isDocumentScope: Bool = false
    var scopedSmartFilter: FilterState? = nil
    var onRemoveUnavailableSmartConditions: (() -> Void)? = nil
    var isSidebar: Bool = false

    let scrollMemory: PanelScrollMemory
    @Binding var showAllTags: Bool
    @Binding var moreFiltersExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            titleBar
            if filterState.isActive {
                HStack(spacing: Spacing.sm) {
                    Menu {
                        ForEach(activeConditions, id: \.dimension) { condition in
                            Button {
                                filterState.remove(condition.dimension)
                            } label: {
                                Label(condition.title, systemImage: "xmark.circle")
                            }
                        }
                    } label: {
                        Label(String.localizedStringWithFormat(
                            String(localized: "filterActiveConditions", defaultValue: "已选 %lld 项条件"),
                            filterState.activeCount
                        ), systemImage: "line.3.horizontal.decrease.circle")
                        .font(Typography.panelSupporting)
                    }
                    .menuStyle(.borderlessButton)
                    .help(String(localized: "filterRemoveConditionHint", defaultValue: "查看或移除单个筛选条件"))
                    .accessibilityIdentifier("filterActiveConditions")
                    Spacer(minLength: 0)
                    Button(action: onCreateSmartFolder) {
                        Image(systemName: "folder.badge.plus")
                            .foregroundStyle(Surface.activeControl)
                            .frame(width: PhotosChromeRhythm.panelActionHeight, height: PhotosChromeRhythm.panelActionHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Copy.Accessibility.a11yCreateSmartFolder)
                    .help(Copy.Accessibility.a11yCreateSmartFolder)
                    .accessibilityHint(String(localized: "smartFolderExcludesSearch", defaultValue: "智能项目保存筛选条件，不包含当前搜索词或侧边栏范围。"))
                    .accessibilityIdentifier("activeFiltersCreateSmartFolder")
                }
            }
            Rectangle().fill(Surface.WorkspaceLayer.rule).frame(height: 1).accessibilityHidden(true)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    if hasUnavailableSmartConditions {
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(String(localized: "filterSmartProjectUnavailableCleanup", defaultValue: "智能项目引用了不可用的项目或标签。移除这些条件可能增加匹配素材。"))
                                .font(Typography.panelSupporting).foregroundStyle(Surface.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("filterSmartProjectUnavailable")
                            if let onRemoveUnavailableSmartConditions {
                                Button(String(localized: "filterRemoveUnavailableSmartConditions", defaultValue: "移除不可用条件"), action: onRemoveUnavailableSmartConditions)
                                    .sheetSecondaryActionStyle()
                                    .accessibilityIdentifier("filterRemoveUnavailableSmartConditions")
                            }
                        }
                    }
                    mediaSection
                    tagsSection
                    colorSection
                    ratingSection
                    moreFiltersSection
                }
            }
            .modifier(RememberPanelScroll(scrollMemory))
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, isSidebar ? PhotosChromeRhythm.horizontalInset : PopoverMetrics.padding)
        .padding(.vertical, isSidebar ? Spacing.md : PopoverMetrics.padding)
        .frame(minWidth: 250, maxWidth: isSidebar ? .infinity : 270, maxHeight: isSidebar ? .infinity : nil, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Accessibility.a11yFilterPanel)
        .accessibilityIdentifier("libraryFilterInspector")
    }

    private var titleBar: some View {
        HStack(spacing: Spacing.sm) {
            InspectorHeading(title: Copy.Navigation.filter) {
                HStack(spacing: Spacing.xs) {
                    if !scopeTitle.isEmpty {
                        Text(String(localized: "searchScope", defaultValue: "范围：") + scopeTitle)
                            .lineLimit(1)
                            .help(scopeTitle)
                    }
                    if !scopeTitle.isEmpty && (isSearchUpdating || resultCount != nil) {
                        Text(verbatim: "·").accessibilityHidden(true)
                    }
                    if isSearchUpdating {
                        Text(String(localized: "searchUpdating", defaultValue: "正在搜索…"))
                            .fixedSize()
                    } else if let resultCount {
                        Text(String.localizedStringWithFormat(
                            String(localized: "searchResultCount", defaultValue: "%lld 项素材"), resultCount
                        ))
                        .monospacedDigit()
                        .fixedSize()
                    }
                }
            }
            Spacer(minLength: 0)
            if filterState.isActive {
                Button {
                    filterState.removeAll()
                } label: {
                    Text(Copy.Library.activeFiltersClear)
                        .font(Typography.panelAction)
                        .foregroundStyle(Surface.textSecondary)
                        .padding(.horizontal, Spacing.xxs)
                        .frame(minHeight: PhotosChromeRhythm.panelActionHeight)
                        .contentShape(Rectangle())
                }
                // Clear is a tertiary, reversible action; the close button is
                // the only header control that dismisses the panel.
                .buttonStyle(.plain)
                .help(String(localized: "filterClearKeepsSearch", defaultValue: "清除筛选条件，保留搜索词和当前范围"))
                .accessibilityIdentifier("activeFiltersClearAll")
            }
            InspectorCloseButton(
                label: Copy.Library.filterCloseLabel, identifier: "libraryFilterClose", action: onClose
            )
            .keyboardShortcut(.cancelAction)
        }
    }

    // MARK: - Derived state

    var visibleTags: [Tag] {
        let sorted = tags.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard !showAllTags else { return sorted }
        let selected = sorted.filter { filterState.tags.contains($0.id) }
        let others = sorted.filter { !filterState.tags.contains($0.id) }
        return selected + others.prefix(max(0, 8 - selected.count))
    }

    var moreFiltersCount: Int {
        filterState.folders.count + (filterState.importedFrom == nil && filterState.importedBefore == nil ? 0 : 1)
    }

    private struct ActiveCondition {
        let dimension: FilterState.Dimension
        let title: String
    }

    private var activeConditions: [ActiveCondition] {
        var items: [ActiveCondition] = []
        for kind in LibraryMediaKind.allCases where filterState.mediaKinds.contains(kind) {
            items.append(.init(dimension: .mediaKindOption(kind), title: kind.sidebarTitle))
        }
        for format in DocumentFormat.allCases where filterState.documentFormats.contains(format) {
            items.append(.init(dimension: .documentFormatOption(format), title: format.title))
        }
        for id in filterState.folders.sorted(by: { $0.uuidString < $1.uuidString }) {
            items.append(.init(dimension: .folder(id), title: folders.first(where: { $0.id == id })?.name ?? String(localized: "filterUnavailableProject", defaultValue: "不可用的项目")))
        }
        for id in filterState.tags.sorted(by: { $0.uuidString < $1.uuidString }) {
            items.append(.init(dimension: .tag(id), title: tags.first(where: { $0.id == id }).map { "#\($0.name)" } ?? String(localized: "filterUnavailableTag", defaultValue: "不可用的标签")))
        }
        for label in PhotoColorLabelPresentation.labels {
            let value = label.value ?? "none"
            if filterState.colorLabels.contains(value) { items.append(.init(dimension: .colorLabelOption(value), title: label.name)) }
        }
        if filterState.unratedOnly { items.append(.init(dimension: .rating, title: Copy.Feedback.detailNoRating)) }
        else if filterState.minRating > 0 { items.append(.init(dimension: .rating, title: Copy.Library.filterShowMinimumRating(filterState.minRating))) }
        if let size = filterState.sizeRange { items.append(.init(dimension: .sizeRange, title: size.title)) }
        if let date = filterState.importDateDescription { items.append(.init(dimension: .importDate, title: date)) }
        return items
    }

    var shouldShowDocumentFormat: Bool {
        filterState.mediaKinds.contains(.document) || (filterState.mediaKinds.isEmpty && isDocumentScope)
    }

    var documentFormatSummary: String {
        if filterState.documentFormats.isEmpty {
            return String(localized: "filterAllDocumentFormats", defaultValue: "全部文档格式")
        }
        return DocumentFormat.allCases
            .filter { filterState.documentFormats.contains($0) }
            .map(\.title)
            .joined(separator: "、")
    }

    var sizeRangeSummary: String {
        filterState.sizeRange?.title
            ?? String(localized: "filterAnySize", defaultValue: "不限大小")
    }

    var projectSummary: String {
        if filterState.folders.isEmpty { return Copy.Batch.allAlbumsTitle }
        let names = FilterProjectOptions.matches(folders, query: "")
            .filter { filterState.folders.contains($0.folder.id) }
            .map { $0.folder.name }
        return names.isEmpty ? String(localized: "filterUnavailableProject", defaultValue: "不可用的项目") : names.joined(separator: "、")
    }

    func projectPathTitle(_ option: FilterProjectOptions.Option) -> String {
        [option.parentPath, option.folder.name].compactMap { $0 }.joined(separator: " / ")
    }

    private var hasUnavailableSmartConditions: Bool {
        guard let scopedSmartFilter else { return false }
        return !scopedSmartFilter.missingProjectIDs(available: Set(folders.map(\.id))).isEmpty
            || !scopedSmartFilter.missingTagIDs(available: Set(tags.map(\.id))).isEmpty
    }

    // MARK: - Row helpers

    func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(Typography.panelFieldLabel)
            .foregroundStyle(Surface.textSecondary)
    }

    /// One inspector-style field row: a quiet 72 pt label and a neutral value
    /// menu. Menu labels inherit the window tint by default, which reads as an
    /// active selection even when the filter is unset; the explicit primary
    /// color keeps every value visually equal until the user opens it.
    func menuField<Content: View>(
        _ title: String,
        value: String,
        identifier: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            fieldLabel(title)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            Menu {
                content()
            } label: {
                Text(value)
                    .font(Typography.panelFieldValue)
                    .foregroundStyle(Surface.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .help(value)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(identifier)
        }
    }

}

/// Deterministic paths distinguish identically named nested projects; broken
/// parent references and cycles cannot make browsing recurse indefinitely.
enum FilterProjectOptions {
    struct Option {
        let folder: Folder
        let parentPath: String?
    }

    static func matches(_ folders: [Folder], query: String) -> [Option] {
        let byID = Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return folders.map { folder in
            var parent = folder.parentID
            var visited: Set<UUID> = [folder.id]
            var names: [String] = []
            while let id = parent, visited.insert(id).inserted, let ancestor = byID[id] {
                names.append(ancestor.name)
                parent = ancestor.parentID
            }
            let path = names.reversed().joined(separator: " / ")
            return Option(folder: folder, parentPath: path.isEmpty ? nil : path)
        }.filter { option in
            needle.isEmpty || option.folder.name.localizedCaseInsensitiveContains(needle) || (option.parentPath?.localizedCaseInsensitiveContains(needle) ?? false)
        }.sorted { a, b in
            let left = [a.parentPath, a.folder.name].compactMap { $0 }.joined(separator: " / ")
            let right = [b.parentPath, b.folder.name].compactMap { $0 }.joined(separator: " / ")
            let order = left.localizedStandardCompare(right)
            return order == .orderedSame ? a.folder.id.uuidString < b.folder.id.uuidString : order == .orderedAscending
        }
    }
}
