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

    @Environment(\.colorScheme) private var colorScheme
    @State private var showAllTags = false
    @State private var moreFiltersExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            titleBar
            if !scopeTitle.isEmpty || resultCount != nil {
                HStack {
                    if !scopeTitle.isEmpty {
                        Text(String(localized: "searchScope", defaultValue: "范围：") + scopeTitle)
                            .lineLimit(1)
                            .help(scopeTitle)
                    }
                    Spacer(minLength: 4)
                    if isSearchUpdating {
                        Text(String(localized: "searchUpdating", defaultValue: "正在搜索…")).fixedSize()
                    } else if let resultCount { Text(String.localizedStringWithFormat(String(localized: "searchResultCount", defaultValue: "%lld 项素材"), resultCount)).fixedSize() }
                }
                .font(Typography.panelSupporting).foregroundStyle(Surface.textSecondary)
            }
            if filterState.isActive {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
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
                }
            }
            Divider()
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
                            .controlSize(.small)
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
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The footer is part of the scroll view's safe area so a short
            // window reserves room for it instead of clipping it below the
            // panel's bottom edge.
            .layoutPriority(1)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if filterState.isActive {
                    activeFooter
                }
            }
        }
        .padding(.horizontal, isSidebar ? Spacing.lg : PopoverMetrics.padding)
        .padding(.vertical, isSidebar ? Spacing.md : PopoverMetrics.padding)
        .frame(minWidth: 250, maxWidth: isSidebar ? .infinity : 270, maxHeight: isSidebar ? .infinity : nil, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yFilterPanel)
        .accessibilityIdentifier("libraryFilterInspector")
    }

    private var activeFooter: some View {
        VStack(alignment: .trailing, spacing: Spacing.xs) {
            Button {
                onCreateSmartFolder()
            } label: {
                Label(Copy.a11yCreateSmartFolder, systemImage: "folder.badge.plus")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(String(localized: "smartFolderExcludesSearch", defaultValue: "智能项目保存筛选条件，不包含当前搜索词或侧边栏范围。"))
            .accessibilityHint(String(localized: "smartFolderExcludesSearch", defaultValue: "智能项目保存筛选条件，不包含当前搜索词或侧边栏范围。"))
            .accessibilityIdentifier("activeFiltersCreateSmartFolder")
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, Spacing.sm)
        .background(Surface.chrome)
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
                        .font(Typography.panelAction)
                        .foregroundStyle(Surface.textSecondary)
                        .padding(.horizontal, Spacing.xxs)
                        .frame(minHeight: 24)
                        .contentShape(Rectangle())
                }
                // Clear is a tertiary, reversible action; the close button is
                // the only header control that dismisses the panel.
                .buttonStyle(.plain)
                .help(String(localized: "filterClearKeepsSearch", defaultValue: "清除筛选条件，保留搜索词和当前范围"))
                .accessibilityIdentifier("activeFiltersClearAll")
            }
            Button(action: onClose) {
                Image(systemName: IconNames.xmark)
                    .font(Typography.caption2)
                    .foregroundStyle(Surface.textSecondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Copy.filterCloseLabel)
            .accessibilityLabel(Copy.filterCloseLabel)
            .accessibilityIdentifier("libraryFilterClose")
            .keyboardShortcut(.cancelAction)
        }
        .padding(.bottom, Spacing.xs)
    }

    // MARK: - Fields

    private var mediaSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                fieldLabel(String(localized: "searchFileType", defaultValue: "文件类型"))
                    .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                    .padding(.top, Spacing.xxs)
                FilterFlowLayout(spacing: Spacing.xs, lineSpacing: Spacing.xsPlus) {
                    ForEach(LibraryMediaKind.allCases, id: \.rawValue) { kind in
                        choiceChip(
                            kind.sidebarTitle,
                            isSelected: filterState.mediaKinds.contains(kind),
                            identifier: "filterMediaKind-\(kind.rawValue)"
                        ) {
                            filterState.setMediaKindOption(kind, selected: !filterState.mediaKinds.contains(kind))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if filterState.mediaKinds.count > 1 {
                Text(String(localized: "filterMultipleTypesHint", defaultValue: "匹配任一已选类型；其他筛选条件同时生效。"))
                    .font(Typography.panelSupporting)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("filterMultipleTypesHint")
            }

            if shouldShowDocumentFormat {
                menuField(
                    String(localized: "filterDocumentFormat", defaultValue: "文档格式"),
                    value: documentFormatSummary,
                    identifier: "filterDocumentFormatMenu"
                ) {
                    Button(String(localized: "filterAllDocumentFormats", defaultValue: "全部文档格式")) { filterState.documentFormat = nil }
                    ForEach(DocumentFormat.allCases, id: \.rawValue) { format in
                        Button {
                            if filterState.mediaKinds.isEmpty { filterState.setMediaKind(.document) }
                            if !filterState.documentFormats.insert(format).inserted { filterState.documentFormats.remove(format) }
                        } label: {
                            if filterState.documentFormats.contains(format) { Label(format.title, systemImage: "checkmark") } else { Text(format.title) }
                        }
                    }
                }
                if filterState.mediaKinds.count > 1 && !filterState.documentFormats.isEmpty {
                    Text(String(localized: "filterDocumentFormatMixedHint", defaultValue: "文档格式只限制文档，不影响其他已选类型。"))
                        .font(Typography.panelSupporting).foregroundStyle(Surface.textSecondary)
                }
            }

            menuField(
                String(localized: "filterFileSize", defaultValue: "文件大小"),
                value: sizeRangeSummary,
                identifier: "filterSizeMenu"
            ) {
                Button(String(localized: "filterAnySize", defaultValue: "不限大小")) { filterState.sizeRange = nil }
                ForEach(MaterialSizeRange.allCases, id: \.rawValue) { range in
                    Button { filterState.sizeRange = range } label: {
                        if filterState.sizeRange == range { Label(range.title, systemImage: "checkmark") } else { Text(range.title) }
                    }
                }
            }
            .help(String(localized: "filterSizeWebHint", defaultValue: "网页素材显示本地链接文件的大小。"))
            if filterState.sizeRange != nil && (filterState.mediaKinds.isEmpty || filterState.mediaKinds.contains(.webLink)) {
                Text(String(localized: "filterSizeWebHint", defaultValue: "网页素材显示本地链接文件的大小。"))
                    .font(Typography.panelSupporting)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var tagsSection: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            fieldLabel(Copy.tagLabel)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                .padding(.top, Spacing.xxs)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if tags.isEmpty {
                    Text(Copy.emptyNoTags)
                        .font(Typography.panelSupporting)
                        .foregroundStyle(Surface.textSecondary)
                } else {
                    FilterFlowLayout(spacing: Spacing.xs, lineSpacing: Spacing.xsPlus) {
                        ForEach(visibleTags) { tag in
                            choiceChip(
                                "#\(tag.name)",
                                isSelected: filterState.tags.contains(tag.id),
                                identifier: "filterTag-\(tag.id.uuidString)",
                                wrapsText: true
                            ) {
                                if filterState.tags.contains(tag.id) { filterState.tags.remove(tag.id) }
                                else { filterState.tags.insert(tag.id) }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if tags.count > 8 {
                        showAllButton(isExpanded: showAllTags) { showAllTags.toggle() }
                    }
                    if filterState.tags.count > 1 {
                        Picker("", selection: $filterState.tagMatchMode) {
                            Text(String(localized: "filterTagMatchAny", defaultValue: "任一标签")).tag(TagMatchMode.any)
                            Text(String(localized: "filterTagMatchAll", defaultValue: "全部标签")).tag(TagMatchMode.all)
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented).controlSize(.small)
                        .accessibilityLabel(String(localized: "filterTagMatchMode", defaultValue: "标签匹配方式"))
                        .accessibilityIdentifier("filterTagMatchMode")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var colorSection: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            fieldLabel(String(localized: "searchColor", defaultValue: "色标"))
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                .padding(.top, Spacing.xxs)
            FilterFlowLayout(spacing: Spacing.xs, lineSpacing: Spacing.xsPlus) {
                ForEach(PhotoColorLabelPresentation.labels) { label in
                    colorSwatchButton(label)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var ratingSection: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            fieldLabel(Copy.filterMinimumRating)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                .padding(.top, Spacing.xxs)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.xs) {
                        ratingStars
                        unratedButton
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        ratingStars
                        unratedButton
                    }
                }
                if filterState.minRating > 0 {
                    Text(Copy.filterShowMinimumRating(filterState.minRating))
                        .font(Typography.panelSupporting)
                        .foregroundStyle(Surface.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var ratingStars: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(1..<6, id: \.self) { rating in
                starButton(rating)
            }
        }
    }

    private var moreFiltersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Button {
                moreFiltersExpanded.toggle()
            } label: {
                HStack(spacing: Spacing.xs) {
                    Text(moreFiltersCount > 0 ? "\(Copy.filterMoreOptions) · \(moreFiltersCount)" : Copy.filterMoreOptions)
                        .font(Typography.panelFieldLabel)
                        .foregroundStyle(Surface.textSecondary)
                    Image(systemName: IconNames.chevronRight)
                        .font(Typography.caption2.weight(.semibold))
                        .foregroundStyle(Surface.textSecondary)
                        .rotationEffect(.degrees(moreFiltersExpanded ? 90 : 0))
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Copy.filterMoreOptions)
            .accessibilityLabel(Copy.filterMoreOptions)
            .accessibilityValue(Text(String.localizedStringWithFormat(
                String(localized: "filterMoreConditionsCount", defaultValue: "%lld 项已选条件"),
                moreFiltersCount
            )))
            .accessibilityAddTraits(moreFiltersExpanded ? .isSelected : [])
            .accessibilityIdentifier("filterMoreOptions")

            if moreFiltersExpanded {
                projectField
                importDateField
            }
        }
    }

    private var projectField: some View {
        menuField(
            Copy.sidebarSectionAlbums,
            value: projectSummary,
            identifier: "filterProjectMenu"
        ) {
            Button(Copy.allAlbumsTitle) { filterState.folders.removeAll() }
            Divider()
            ForEach(FilterProjectOptions.matches(folders, query: ""), id: \.folder.id) { option in
                Button {
                    if filterState.folders.contains(option.folder.id) { filterState.folders.remove(option.folder.id) }
                    else { filterState.folders.insert(option.folder.id) }
                } label: {
                    if filterState.folders.contains(option.folder.id) {
                        Label(projectPathTitle(option), systemImage: "checkmark")
                    } else {
                        Text(projectPathTitle(option))
                    }
                }
            }
        }
    }

    private var importDateField: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            fieldLabel(String(localized: "filterImportDate", defaultValue: "导入日期"))
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                .padding(.top, Spacing.xxs)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Toggle(String(localized: "filterStartDate", defaultValue: "起始日期"), isOn: Binding(
                    get: { filterState.importedFrom != nil },
                    set: { enabled in
                        if enabled { filterState.setImportedFromDay(Date()) }
                        else { filterState.importedFrom = nil }
                    }
                )).toggleStyle(.checkbox).controlSize(.small)
                if let start = filterState.importedFrom {
                    DatePicker(String(localized: "filterStartDate", defaultValue: "起始日期"), selection: Binding(
                        get: { filterState.importedFrom ?? start },
                        set: { filterState.setImportedFromDay($0) }
                    ), displayedComponents: .date)
                    .labelsHidden().controlSize(.small)
                    .accessibilityLabel(String(localized: "filterStartDate", defaultValue: "起始日期"))
                    .accessibilityIdentifier("filterImportStartDate")
                }
                Toggle(String(localized: "filterEndDate", defaultValue: "结束日期"), isOn: Binding(
                    get: { filterState.importedBefore != nil },
                    set: { enabled in
                        if enabled { filterState.setImportedThroughDay(Date()) }
                        else { filterState.importedBefore = nil }
                    }
                )).toggleStyle(.checkbox).controlSize(.small)
                if let end = filterState.importedBefore {
                    DatePicker(String(localized: "filterEndDate", defaultValue: "结束日期"), selection: Binding(
                        get: { (filterState.importedBefore ?? end).addingTimeInterval(-1) },
                        set: { filterState.setImportedThroughDay($0) }
                    ), displayedComponents: .date)
                    .labelsHidden().controlSize(.small)
                    .accessibilityLabel(String(localized: "filterEndDate", defaultValue: "结束日期"))
                    .accessibilityIdentifier("filterImportEndDate")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .help(String(localized: "filterImportDateHint", defaultValue: "按加入图库的日期筛选，包含所选的起止日期。"))
    }

    // MARK: - Derived state

    private var visibleTags: [Tag] {
        let sorted = tags.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard !showAllTags else { return sorted }
        let selected = sorted.filter { filterState.tags.contains($0.id) }
        let others = sorted.filter { !filterState.tags.contains($0.id) }
        return selected + others.prefix(max(0, 8 - selected.count))
    }

    private var moreFiltersCount: Int {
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
        if filterState.unratedOnly { items.append(.init(dimension: .rating, title: Copy.detailNoRating)) }
        else if filterState.minRating > 0 { items.append(.init(dimension: .rating, title: Copy.filterShowMinimumRating(filterState.minRating))) }
        if let size = filterState.sizeRange { items.append(.init(dimension: .sizeRange, title: size.title)) }
        if let date = filterState.importDateDescription { items.append(.init(dimension: .importDate, title: date)) }
        return items
    }

    private var shouldShowDocumentFormat: Bool {
        filterState.mediaKinds.contains(.document) || (filterState.mediaKinds.isEmpty && isDocumentScope)
    }

    private var documentFormatSummary: String {
        if filterState.documentFormats.isEmpty {
            return String(localized: "filterAllDocumentFormats", defaultValue: "全部文档格式")
        }
        return DocumentFormat.allCases
            .filter { filterState.documentFormats.contains($0) }
            .map(\.title)
            .joined(separator: "、")
    }

    private var sizeRangeSummary: String {
        filterState.sizeRange?.title
            ?? String(localized: "filterAnySize", defaultValue: "不限大小")
    }

    private var projectSummary: String {
        if filterState.folders.isEmpty { return Copy.allAlbumsTitle }
        let names = FilterProjectOptions.matches(folders, query: "")
            .filter { filterState.folders.contains($0.folder.id) }
            .map { $0.folder.name }
        return names.isEmpty ? String(localized: "filterUnavailableProject", defaultValue: "不可用的项目") : names.joined(separator: "、")
    }

    private func projectPathTitle(_ option: FilterProjectOptions.Option) -> String {
        [option.parentPath, option.folder.name].compactMap { $0 }.joined(separator: " / ")
    }

    private var hasUnavailableSmartConditions: Bool {
        guard let scopedSmartFilter else { return false }
        return !scopedSmartFilter.missingProjectIDs(available: Set(folders.map(\.id))).isEmpty
            || !scopedSmartFilter.missingTagIDs(available: Set(tags.map(\.id))).isEmpty
    }

    // MARK: - Controls

    private func choiceChip(
        _ title: String,
        isSelected: Bool,
        identifier: String,
        wrapsText: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(Typography.panelFieldValue)
                .foregroundStyle(Surface.textPrimary)
                .lineLimit(wrapsText ? nil : 1)
                .fixedSize(horizontal: false, vertical: wrapsText)
                .multilineTextAlignment(.leading)
                .truncationMode(.tail)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .background(
                    Capsule().fill(isSelected ? Surface.selectedStrong(for: colorScheme) : Surface.hover)
                )
                .overlay(
                    Capsule().strokeBorder(
                        isSelected ? Surface.controlAccent : Color.clear,
                        lineWidth: 1
                    )
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    private func colorSwatchButton(_ label: PhotoColorLabelPresentation.Label) -> some View {
        let value = label.value ?? "none"
        let isSelected = filterState.colorLabels.contains(value)
        return Button {
            if isSelected { filterState.colorLabels.remove(value) }
            else { filterState.colorLabels.insert(value) }
        } label: {
            Image(nsImage: PhotoColorLabelPresentation.swatch(
                for: label.value,
                dimension: 14,
                border: label.value == nil ? .secondaryLabelColor : .separatorColor,
                showsEmptyFill: false
            ))
                .overlay {
                    if label.value == nil {
                        Rectangle()
                            .strokeBorder(Surface.textSecondary, lineWidth: 1)
                            .frame(width: 14, height: 14)
                    }
                }
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isSelected ? Surface.selectedStrong(for: colorScheme) : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(isSelected ? Surface.controlAccent : Color.clear, lineWidth: 1.5)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label.name)
        .accessibilityLabel(label.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("filterColor-\(value)")
    }

    private func starButton(_ rating: Int) -> some View {
        Button {
            filterState.setRatingFilter(minimum: filterState.minRating == rating && !filterState.unratedOnly ? 0 : rating)
        } label: {
            Image(systemName: rating <= filterState.minRating ? IconNames.starFill : IconNames.star)
                // 已评星级与网格/列表统一为墨色实心星：黄星配浅画布只有 1.38:1。
                .font(Typography.body)
                .foregroundStyle(rating <= filterState.minRating ? Surface.textPrimary : Surface.textSecondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(Copy.filterShowMinimumRating(rating))
        .accessibilityLabel(Copy.filterShowMinimumRating(rating))
        .accessibilityAddTraits(filterState.minRating == rating ? .isSelected : [])
        .accessibilityIdentifier("filterRating-\(rating)")
    }

    private var unratedButton: some View {
        Button {
            if filterState.unratedOnly { filterState.setRatingFilter(minimum: 0) }
            else { filterState.setUnratedOnly() }
        } label: {
            Text(Copy.detailNoRating)
                .font(Typography.panelFieldValue)
                .foregroundStyle(filterState.unratedOnly ? Surface.textPrimary : Surface.textSecondary)
                .padding(.horizontal, Spacing.xxs)
                .frame(minHeight: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(String(localized: "filterUnrated", defaultValue: "未评分"))
        .accessibilityLabel(String(localized: "filterUnrated", defaultValue: "未评分"))
        .accessibilityAddTraits(filterState.unratedOnly ? .isSelected : [])
        .accessibilityIdentifier("filterUnratedOnly")
    }

    // MARK: - Row helpers

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(Typography.panelFieldLabel)
            .foregroundStyle(Surface.textSecondary)
    }

    /// One inspector-style field row: a quiet 72 pt label and a neutral value
    /// menu. Menu labels inherit the window tint by default, which reads as an
    /// active selection even when the filter is unset; the explicit primary
    /// color keeps every value visually equal until the user opens it.
    private func menuField<Content: View>(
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

    private func showAllButton(isExpanded: Bool, action: @escaping () -> Void) -> some View {
        Button(isExpanded ? String(localized: "filterShowLess", defaultValue: "收起") : String(localized: "filterShowAll", defaultValue: "显示全部"), action: action)
            .buttonStyle(.plain).font(Typography.panelAction).foregroundStyle(Surface.textSecondary)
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

/// Wraps variable-width controls onto as many lines as the inspector column
/// needs. Chips are capped so a single long tag cannot overflow the 208 pt
/// control area.
private struct FilterFlowLayout: Layout {
    let spacing: CGFloat
    let lineSpacing: CGFloat

    private func size(of subview: LayoutSubview, availableWidth: CGFloat) -> CGSize {
        subview.sizeThatFits(
            ProposedViewSize(width: min(160, availableWidth), height: nil)
        )
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let availableWidth = proposal.width ?? .infinity
        var lineWidth: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var widestLine: CGFloat = 0

        for subview in subviews {
            let itemSize = size(of: subview, availableWidth: availableWidth)
            if lineWidth > 0, lineWidth + spacing + itemSize.width > availableWidth {
                widestLine = max(widestLine, lineWidth)
                totalHeight += lineHeight + lineSpacing
                lineWidth = 0
                lineHeight = 0
            }
            lineWidth += (lineWidth > 0 ? spacing : 0) + itemSize.width
            lineHeight = max(lineHeight, itemSize.height)
        }

        widestLine = max(widestLine, lineWidth)
        return CGSize(
            width: availableWidth.isFinite ? availableWidth : widestLine,
            height: totalHeight + lineHeight
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let availableWidth = bounds.width
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let itemSize = size(of: subview, availableWidth: availableWidth)
            if x > bounds.minX, x + spacing + itemSize.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            if x > bounds.minX { x += spacing }
            subview.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(width: itemSize.width, height: itemSize.height)
            )
            x += itemSize.width
            lineHeight = max(lineHeight, itemSize.height)
        }
    }
}
