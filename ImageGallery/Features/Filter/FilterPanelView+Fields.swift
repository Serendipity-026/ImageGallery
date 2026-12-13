import SwiftUI

extension FilterPanelView {
    // MARK: - Fields

    var mediaSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(String(localized: "searchFileType", defaultValue: "文件类型"))
                    .font(Typography.panelGroupTitle)
                    .foregroundStyle(Surface.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                BalancedChoiceLayout(spacing: Spacing.xs) {
                    ForEach(LibraryMediaKind.allCases, id: \.rawValue) { kind in
                        ChoiceChip(
                            title: kind.sidebarTitle,
                            isSelected: filterState.mediaKinds.contains(kind),
                            identifier: "filterMediaKind-\(kind.rawValue)",
                            fillsColumn: true,
                            wrapsText: true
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

    var tagsSection: some View {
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
                    ChoiceFlowLayout(spacing: Spacing.xs, lineSpacing: Spacing.xsPlus) {
                        ForEach(visibleTags) { tag in
                            ChoiceChip(
                                title: "#\(tag.name)",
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
                        InspectorTagExpansionButton(isExpanded: showAllTags) { showAllTags.toggle() }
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

    var colorSection: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            fieldLabel(String(localized: "searchColor", defaultValue: "色标"))
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                .padding(.top, Spacing.xxs)
            ChoiceFlowLayout(spacing: Spacing.xs, lineSpacing: Spacing.xsPlus) {
                ForEach(PhotoColorLabelPresentation.labels) { label in
                    let value = label.value ?? "none"
                    ColorLabelSwatchButton(
                        label: label,
                        isSelected: filterState.colorLabels.contains(value),
                        identifier: "filterColor-\(value)"
                    ) {
                        if filterState.colorLabels.contains(value) { filterState.colorLabels.remove(value) }
                        else { filterState.colorLabels.insert(value) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    var ratingSection: some View {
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

    var moreFiltersSection: some View {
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

    // MARK: - Controls

    private func starButton(_ rating: Int) -> some View {
        Button {
            filterState.setRatingFilter(minimum: filterState.minRating == rating && !filterState.unratedOnly ? 0 : rating)
        } label: {
            Image(systemName: rating <= filterState.minRating ? IconNames.starFill : IconNames.star)
                // 已评星级与网格/列表统一为墨色实心星：黄星配浅画布只有 1.38:1。
                .font(Typography.body)
                .foregroundStyle(rating <= filterState.minRating ? Surface.textPrimary : Surface.textSecondary)
                .frame(width: PhotosChromeRhythm.panelActionHeight, height: PhotosChromeRhythm.panelActionHeight)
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
                .frame(minHeight: PhotosChromeRhythm.panelActionHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(String(localized: "filterUnrated", defaultValue: "未评分"))
        .accessibilityLabel(String(localized: "filterUnrated", defaultValue: "未评分"))
        .accessibilityAddTraits(filterState.unratedOnly ? .isSelected : [])
        .accessibilityIdentifier("filterUnratedOnly")
    }
}
