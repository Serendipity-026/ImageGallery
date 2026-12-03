import SwiftUI

/// SwiftUI filter panel for folder, tag, shape, and rating filters.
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
    @State private var projectsExpanded = true
    @State private var tagsExpanded = true
    @State private var projectQuery = ""
    @State private var tagQuery = ""
    @State private var showAllProjects = false
    @State private var showAllTags = false

    private var panelHeight: CGFloat {
        let base = min(CGFloat(52 + folders.count * 24 + tags.count * 24 + 150), 340)
        return filterState.isActive ? min(base + 76, 420) : base
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            titleBar
            if !scopeTitle.isEmpty || resultCount != nil {
                HStack {
                    if !scopeTitle.isEmpty { Text(String(localized: "searchScope", defaultValue: "范围：") + scopeTitle).lineLimit(1) }
                    Spacer(minLength: 4)
                    if isSearchUpdating {
                        Text(String(localized: "searchUpdating", defaultValue: "正在搜索…")).fixedSize()
                    } else if let resultCount { Text(String.localizedStringWithFormat(String(localized: "searchResultCount", defaultValue: "%lld 项素材"), resultCount)).fixedSize() }
                }
                .font(Typography.caption).foregroundStyle(Surface.textSecondary)
            }
            Divider()
            if hasUnavailableSmartConditions {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(String(localized: "filterSmartProjectUnavailableCleanup", defaultValue: "智能项目引用了不可用的项目或标签。移除这些条件可能增加匹配素材。"))
                        .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("filterSmartProjectUnavailable")
                    if let onRemoveUnavailableSmartConditions {
                        Button(String(localized: "filterRemoveUnavailableSmartConditions", defaultValue: "移除不可用条件"), action: onRemoveUnavailableSmartConditions)
                            .controlSize(.small)
                            .accessibilityIdentifier("filterRemoveUnavailableSmartConditions")
                    }
                }
            }
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    if filterState.isActive {
                        activeFiltersSection
                    }
                    mediaSection
                    foldersSection
                    tagsSection
                    ratingSection
                    colorSection
                    shapesSection
                }
            }
            // Keep the native scroll rail out of short filter lists, then
            // reveal it when additional folders or tags exceed the popover's
            // readable measure.
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity, maxHeight: isSidebar ? .infinity : panelHeight)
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
            Text(String(localized: "smartFolderExcludesSearch", defaultValue: "智能项目保存筛选条件，不包含当前搜索词或侧边栏范围。"))
                .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                onCreateSmartFolder()
            } label: {
                Label(Copy.a11yCreateSmartFolder, systemImage: "folder.badge.plus")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help(Copy.a11yCreateSmartFolder)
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
                        .font(Typography.supportingText.weight(.medium))
                        .foregroundStyle(Surface.textSecondary)
                        .padding(.horizontal, Spacing.xxs)
                        .frame(minHeight: 24)
                        .contentShape(Rectangle())
                }
                // Clear is a tertiary, reversible action. Keeping it plain
                // leaves Done as the only bordered control in the panel header.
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
                        .accessibilityIdentifier("filterActiveChip-\(chip.id)")
                    }
                }
            }
            .frame(maxWidth: .infinity)
            if !missingProjectIDs.isEmpty || !missingTagIDs.isEmpty {
                Text(String(localized: "filterUnavailableConditions", defaultValue: "部分项目或标签已不可用，可移除对应条件。"))
                    .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("filterUnavailableConditions")
            }
            Text(filterState.tags.count > 1 && filterState.tagMatchMode == .all
                 ? String(localized: "filterCombinationAllTags", defaultValue: "标签需全部匹配；其他同组条件匹配任一项，不同组条件需同时满足。")
                 : String(localized: "filterCombinationHint", defaultValue: "同组多选符合任一项即可；不同组的条件需同时满足。"))
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("filterCombinationHint")
        }
    }

    private var activeChips: [FilterChip] {
        var chips: [FilterChip] = []
        for option in FilterProjectOptions.matches(folders, query: "") where filterState.folders.contains(option.folder.id) {
            let folder = option.folder
            chips.append(
                FilterChip(
                    id: "folder-\(folder.id.uuidString)",
                    title: [option.parentPath, folder.name].compactMap { $0 }.joined(separator: " / "),
                    dimension: .folder(folder.id)
                )
            )
        }
        for (index, id) in missingProjectIDs.enumerated() {
            let name = String.localizedStringWithFormat(String(localized: "filterMissingProjectNumber", defaultValue: "不可用项目 %lld"), index + 1)
            chips.append(FilterChip(id: "missing-folder-\(id.uuidString)", title: name, dimension: .folder(id)))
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
        for (index, id) in missingTagIDs.enumerated() {
            let name = String.localizedStringWithFormat(String(localized: "filterMissingTagNumber", defaultValue: "不可用标签 %lld"), index + 1)
            chips.append(FilterChip(id: "missing-tag-\(id.uuidString)", title: name, dimension: .tag(id)))
        }
        if filterState.tags.count > 1 && filterState.tagMatchMode == .all {
            chips.append(FilterChip(id: "tag-mode", title: String(localized: "filterTagModeAll", defaultValue: "标签：全部匹配"), dimension: .tagMatchMode))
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
        if filterState.unratedOnly {
            chips.append(FilterChip(id: "rating-unrated", title: String(localized: "filterUnrated", defaultValue: "未评分"), dimension: .rating))
        }
        for kind in LibraryMediaKind.allCases where filterState.mediaKinds.contains(kind) {
            chips.append(FilterChip(id: "media-kind-\(kind.rawValue)", title: String(localized: "searchFileType", defaultValue: "文件类型") + "：" + kind.sidebarTitle, dimension: .mediaKindOption(kind)))
        }
        for label in PhotoColorLabelPresentation.labels where filterState.colorLabels.contains(label.value ?? "none") {
            let color = label.value ?? "none"
            chips.append(FilterChip(id: "color-label-\(color)", title: String(localized: "searchColor", defaultValue: "色标") + "：" + label.name, dimension: .colorLabelOption(color)))
        }
        if let range = filterState.sizeRange {
            chips.append(FilterChip(id: "file-size", title: String(localized: "filterFileSize", defaultValue: "本地文件大小") + "：" + range.title, dimension: .sizeRange))
        }
        for format in DocumentFormat.allCases where filterState.documentFormats.contains(format) {
            chips.append(FilterChip(id: "document-format-\(format.rawValue)", title: String(localized: "filterDocumentFormat", defaultValue: "文档格式") + "：" + format.title, dimension: .documentFormatOption(format)))
        }
        if let date = filterState.importDateDescription {
            chips.append(FilterChip(id: "import-date", title: String(localized: "filterImportDate", defaultValue: "导入日期") + "：" + date, dimension: .importDate))
        }
        return chips
    }

    private var missingProjectIDs: [UUID] {
        filterState.missingProjectIDs(available: Set(folders.map(\.id)))
    }

    private var missingTagIDs: [UUID] {
        filterState.missingTagIDs(available: Set(tags.map(\.id)))
    }

    private var hasUnavailableSmartConditions: Bool {
        guard let scopedSmartFilter else { return false }
        return !scopedSmartFilter.missingProjectIDs(available: Set(folders.map(\.id))).isEmpty
            || !scopedSmartFilter.missingTagIDs(available: Set(tags.map(\.id))).isEmpty
    }

    private var mediaKindSummary: String {
        if filterState.mediaKinds.isEmpty {
            return String(localized: "searchAllTypes", defaultValue: "全部类型")
        }
        return LibraryMediaKind.allCases
            .filter { filterState.mediaKinds.contains($0) }
            .map(\.sidebarTitle)
            .joined(separator: "、")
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

    private var colorLabelSummary: String {
        if filterState.colorLabels.isEmpty {
            return String(localized: "searchAnyColor", defaultValue: "不限色标")
        }
        return PhotoColorLabelPresentation.labels
            .filter { filterState.colorLabels.contains($0.value ?? "none") }
            .map(\.name)
            .joined(separator: "、")
    }

    private var mediaSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            sectionHeader(String(localized: "filterMaterialProperties", defaultValue: "素材属性"))
            menuField(
                String(localized: "searchFileType", defaultValue: "文件类型"),
                value: mediaKindSummary,
                identifier: "filterMediaKindMenu"
            ) {
                Button(String(localized: "searchAllTypes", defaultValue: "全部类型")) { filterState.setMediaKind(nil) }
                ForEach(LibraryMediaKind.allCases, id: \.rawValue) { kind in
                    Button { filterState.setMediaKindOption(kind, selected: !filterState.mediaKinds.contains(kind)) } label: {
                        if filterState.mediaKinds.contains(kind) { Label(kind.sidebarTitle, systemImage: "checkmark") } else { Text(kind.sidebarTitle) }
                    }
                }
            }
            if filterState.mediaKinds.contains(.document) || (filterState.mediaKinds.isEmpty && isDocumentScope) {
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
                        .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                }
            }
            menuField(
                String(localized: "filterFileSize", defaultValue: "本地文件大小"),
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
            Text(String(localized: "filterSizeWebHint", defaultValue: "网页素材显示本地链接文件的大小。"))
                .font(Typography.caption).foregroundStyle(Surface.textSecondary)
            importDateSection
            Divider()
        }
    }

    private var importDateSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            fieldLabel(String(localized: "filterImportDate", defaultValue: "导入日期"))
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
            Text(String(localized: "filterImportDateHint", defaultValue: "按加入图库的日期筛选，包含所选的起止日期。"))
                .font(Typography.caption).foregroundStyle(Surface.textSecondary)
        }
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            menuField(
                String(localized: "searchColor", defaultValue: "色标"),
                value: colorLabelSummary,
                identifier: "filterColorMenu"
            ) {
                Button(String(localized: "searchAnyColor", defaultValue: "不限色标")) { filterState.colorLabel = nil }
                ForEach(PhotoColorLabelPresentation.labels) { label in
                    Button {
                        let value = label.value ?? "none"
                        if !filterState.colorLabels.insert(value).inserted { filterState.colorLabels.remove(value) }
                    } label: {
                        if filterState.colorLabels.contains(label.value ?? "none") { Label(label.name, systemImage: "checkmark") } else { Text(label.name) }
                    }
                }
            }
            Divider()
        }
    }

    private var foldersSection: some View {
        Group {
            if !folders.isEmpty {
                DisclosureGroup(isExpanded: $projectsExpanded) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        if folders.count > 8 || !projectQuery.isEmpty {
                            TextField(String(localized: "filterFindProject", defaultValue: "查找项目"), text: $projectQuery)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("filterProjectSearch")
                        }
                        let options = FilterProjectOptions.matches(folders, query: projectQuery)
                        ForEach(Array((showAllProjects ? options : Array(options.prefix(8)))) , id: \.folder.id) { option in
                            filterRow(
                                option.folder.name,
                                isSelected: filterState.folders.contains(option.folder.id),
                                detail: option.parentPath,
                                identifier: "filterProject-\(option.folder.id.uuidString)"
                            ) { on in
                                if on { filterState.folders.insert(option.folder.id) }
                                else { filterState.folders.remove(option.folder.id) }
                            }
                        }
                        if options.isEmpty { emptyOptionText }
                        if options.count > 8 {
                            showAllButton(isExpanded: showAllProjects) { showAllProjects.toggle() }
                        }
                        Text(String(localized: "filterProjectDirectMembership", defaultValue: "选择项目仅匹配直接加入该项目的素材。"))
                            .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Spacing.xs)
                } label: {
                    sectionHeader(Copy.filterCategoryFolder)
                }
                Divider()
            }
        }
    }

    private var tagsSection: some View {
        Group {
            if !tags.isEmpty {
                DisclosureGroup(isExpanded: $tagsExpanded) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        if tags.count > 8 || !tagQuery.isEmpty {
                            TextField(String(localized: "filterFindTag", defaultValue: "查找标签"), text: $tagQuery)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("filterTagSearch")
                        }
                        if filterState.tags.count > 1 {
                            Picker(String(localized: "filterTagMatchMode", defaultValue: "标签匹配方式"), selection: $filterState.tagMatchMode) {
                                Text(String(localized: "filterTagMatchAny", defaultValue: "任一标签")).tag(TagMatchMode.any)
                                Text(String(localized: "filterTagMatchAll", defaultValue: "全部标签")).tag(TagMatchMode.all)
                            }
                            .pickerStyle(.segmented).controlSize(.small)
                            .accessibilityIdentifier("filterTagMatchMode")
                        }
                        let query = tagQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                        let matches = tags.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
                            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                        ForEach(Array(showAllTags ? matches : Array(matches.prefix(8)))) { tag in
                            filterRow(
                                tag.name,
                                isSelected: filterState.tags.contains(tag.id),
                                identifier: "filterTag-\(tag.id.uuidString)"
                            ) { on in
                                if on { filterState.tags.insert(tag.id) }
                                else { filterState.tags.remove(tag.id) }
                            }
                        }
                        if matches.isEmpty { emptyOptionText }
                        if matches.count > 8 {
                            showAllButton(isExpanded: showAllTags) { showAllTags.toggle() }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Spacing.xs)
                } label: {
                    sectionHeader(Copy.tagLabel)
                }
                Divider()
            }
        }
    }

    private var shapesSection: some View {
        Group {
            sectionHeader(Copy.filterCategoryShape)
            Text(String(localized: "filterShapeNeedsDimensions", defaultValue: "仅匹配具有有效宽高的素材。"))
                .font(Typography.caption).foregroundStyle(Surface.textSecondary)
            ForEach(PhotoShape.allCases) { shape in
                filterRow(
                    photoShapeName(shape),
                    isSelected: filterState.shapes.contains(shape),
                    identifier: "filterShape-\(shape.rawValue)"
                ) { on in
                    if on { filterState.shapes.insert(shape) }
                    else { filterState.shapes.remove(shape) }
                }
            }
            Divider()
        }
    }

    private var ratingSection: some View {
        Group {
            sectionHeader(String(localized: "searchRating", defaultValue: "评分"))
            HStack(spacing: Spacing.xs) {
                Button {
                    filterState.setRatingFilter(minimum: 0)
                } label: {
                    Text(Copy.ratingAny)
                        .font(Typography.caption)
                        // 强调色在浅色面板上只有 3.65:1，当正文不合格；选中态用墨色。
                        .foregroundStyle(filterState.minRating == 0 && !filterState.unratedOnly ? Surface.textPrimary : .secondary)
                        .frame(minHeight: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Copy.filterShowAllRatings)
                .accessibilityLabel(Copy.filterShowAllRatings)
                .accessibilityAddTraits(filterState.minRating == 0 && !filterState.unratedOnly ? .isSelected : [])
                .accessibilityIdentifier("filterRatingAny")

                ForEach(1..<6, id: \.self) { rating in
                    Button {
                        filterState.setRatingFilter(minimum: filterState.minRating == rating && !filterState.unratedOnly ? 0 : rating)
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
                    .accessibilityIdentifier("filterRating-\(rating)")
                }
            }
            Toggle(String(localized: "filterUnrated", defaultValue: "未评分"), isOn: Binding(
                get: { filterState.unratedOnly },
                set: { on in
                    if on { filterState.setUnratedOnly() }
                    else { filterState.setRatingFilter(minimum: 0) }
                }
            )).toggleStyle(.checkbox).controlSize(.small)
                .accessibilityIdentifier("filterUnratedOnly")
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title).font(Typography.panelSectionTitle).foregroundStyle(Surface.textSecondary)
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(PhotoInfoInspectorTypography.fieldLabel)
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
                    .font(PhotoInfoInspectorTypography.fieldValue)
                    .foregroundStyle(Surface.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(identifier)
        }
    }

    private func photoShapeName(_ shape: PhotoShape) -> String {
        switch shape {
        case .landscape: return Copy.shapeLandscape
        case .portrait: return Copy.shapePortrait
        case .square: return Copy.shapeSquare
        @unknown default: return Copy.shapeOther
        }
    }

    private var emptyOptionText: some View {
        Text(String(localized: "filterNoOptions", defaultValue: "没有匹配的选项"))
            .font(Typography.caption).foregroundStyle(Surface.textSecondary)
    }

    private func showAllButton(isExpanded: Bool, action: @escaping () -> Void) -> some View {
        Button(isExpanded ? String(localized: "filterShowLess", defaultValue: "收起") : String(localized: "filterShowAll", defaultValue: "显示全部"), action: action)
            .buttonStyle(.plain).font(Typography.caption).foregroundStyle(Surface.textSecondary)
    }

    private func filterRow(_ title: String, isSelected: Bool, detail: String? = nil, identifier: String, onToggle: @escaping (Bool) -> Void) -> some View {
        Toggle(
            isOn: Binding(
                get: { isSelected },
                set: { onToggle($0) }
            )
        ) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Typography.body).lineLimit(1)
                if let detail { Text(detail).font(Typography.caption).foregroundStyle(Surface.textSecondary).lineLimit(1).truncationMode(.middle) }
            }
        }
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .frame(minHeight: detail == nil ? 24 : 36)
        .accessibilityIdentifier(identifier)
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

private struct FilterChip: Identifiable {
    let id: String
    let title: String
    let dimension: FilterState.Dimension
}
