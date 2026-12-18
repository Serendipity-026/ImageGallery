import SwiftUI

extension PhotosMainContentView {
    var searchPanelContent: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(Copy.search).font(Typography.panelHeading)
                Spacer()
                InspectorCloseButton(
                    label: String(localized: "searchClose", defaultValue: "关闭搜索"),
                    identifier: "searchClose", action: dismissWorkspacePanel
                )
            }
            searchInput
            HStack {
                Text(String(localized: "searchScope", defaultValue: "范围：") + model.grid.currentViewTitle)
                Spacer()
                if model.grid.searchText != model.grid.presentedSearchText {
                    Text(String(localized: "searchUpdating", defaultValue: "正在搜索…"))
                } else {
                    Text(searchResultDescription)
                }
            }.font(Typography.caption).foregroundStyle(Surface.textSecondary)
            if model.sidebarSelection != .albums && model.sidebarSelection != .tags {
            HStack(spacing: Spacing.sm) {
                Menu(String(localized: "searchFileType", defaultValue: "文件类型")) {
                    Button(String(localized: "searchAllTypes", defaultValue: "全部类型")) { var filter = model.filterState; filter.setMediaKind(nil); model.setFilterState(filter) }
                    ForEach(LibraryMediaKind.allCases, id: \.rawValue) { kind in
                        Button { var filter = model.filterState; filter.setMediaKindOption(kind, selected: !filter.mediaKinds.contains(kind)); model.setFilterState(filter) } label: {
                            if model.filterState.mediaKinds.contains(kind) { Label(kind.sidebarTitle, systemImage: "checkmark") } else { Text(kind.sidebarTitle) }
                        }
                    }
                }
                Menu(String(localized: "searchProjects", defaultValue: "项目")) {
                    if model.grid.folders.isEmpty { Text(String(localized: "searchNoProjects", defaultValue: "没有项目")) }
                    ForEach(model.grid.folders, id: \.id) { folder in
                        Button { var filter = model.filterState; if !filter.folders.insert(folder.id).inserted { filter.folders.remove(folder.id) }; model.setFilterState(filter) } label: {
                            Label(folder.name, systemImage: model.filterState.folders.contains(folder.id) ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
                Menu(String(localized: "searchTags", defaultValue: "标签")) {
                    if model.grid.allTags.isEmpty { Text(String(localized: "searchNoTags", defaultValue: "没有标签")) }
                    ForEach(model.grid.allTags, id: \.id) { tag in
                        Button { var filter = model.filterState; if !filter.tags.insert(tag.id).inserted { filter.tags.remove(tag.id) }; model.setFilterState(filter) } label: {
                            Label(tag.name, systemImage: model.filterState.tags.contains(tag.id) ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
                Menu(String(localized: "searchRating", defaultValue: "评分")) {
                    Button(String(localized: "searchAnyRating", defaultValue: "不限评分")) { var filter = model.filterState; filter.setRatingFilter(minimum: 0); model.setFilterState(filter) }
                    Button(String(localized: "filterUnrated", defaultValue: "未评分")) { var filter = model.filterState; filter.setUnratedOnly(); model.setFilterState(filter) }
                    ForEach(1...5, id: \.self) { rating in
                        Button("\(rating) ★ 及以上") { var filter = model.filterState; filter.setRatingFilter(minimum: rating); model.setFilterState(filter) }
                    }
                }
                Menu(String(localized: "searchColor", defaultValue: "色标")) {
                    Button(String(localized: "searchAnyColor", defaultValue: "不限色标")) { var filter = model.filterState; filter.colorLabel = nil; model.setFilterState(filter) }
                    ForEach(PhotoColorLabelPresentation.labels) { label in
                        Button {
                            var filter = model.filterState
                            let value = label.value ?? "none"
                            if !filter.colorLabels.insert(value).inserted { filter.colorLabels.remove(value) }
                            model.setFilterState(filter)
                        } label: {
                            if model.filterState.colorLabels.contains(label.value ?? "none") { Label(label.name, systemImage: "checkmark") } else { Text(label.name) }
                        }
                    }
                }
            }.controlSize(.small)
            if model.filterState.isActive || !PhotoSearch.removingKeywords(from: model.grid.searchText).isEmpty {
                HStack(spacing: Spacing.sm) {
                    searchActiveConditions
                    Button(String(localized: "searchClearConditions", defaultValue: "清除筛选条件")) {
                        let text = PhotoSearch.removingConditions(from: model.grid.searchText)
                        model.setFilterState(.empty)
                        model.grid.setSearchTextImmediately(text)
                        isSearchFocused = true
                    }
                    .buttonStyle(.plain)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.activeControl)
                    .fixedSize()
                    .accessibilityIdentifier("searchClearConditions")
                }
            }
            }
            if !model.grid.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (isSearchingMedia && model.filterState.isActive) {
                searchSuggestions
            } else if !model.grid.recentSearches.isEmpty {
                HStack {
                    Text(String(localized: "recentSearches", defaultValue: "最近搜索")).font(Typography.caption.weight(.semibold))
                    Spacer()
                    Menu {
                        Button(String(localized: "clearRecentSearches", defaultValue: "清空最近搜索")) {
                            model.grid.recentSearches.removeAll()
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel(String(localized: "recentSearches", defaultValue: "最近搜索"))
                }.font(Typography.caption)
                ForEach(Array(model.grid.recentSearches.prefix(5)), id: \.self) { query in
                    HStack {
                        Button { model.grid.setSearchTextImmediately(query); applySearch() } label: { Label(query, systemImage: "clock.arrow.circlepath").lineLimit(1) }
                            .buttonStyle(.plain)
                        Spacer()
                        Button { model.grid.recentSearches.removeAll { $0 == query } } label: {
                                Image(systemName: "xmark")
                                    .foregroundStyle(Surface.textSecondary)
                                    .frame(width: PhotosChromeRhythm.panelActionHeight, height: PhotosChromeRhythm.panelActionHeight)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).help(String(localized: "searchRemoveRecent", defaultValue: "移除最近搜索"))
                    }.font(Typography.caption)
                }
            }
        }
        .onChange(of: model.grid.searchText) { _, _ in selectedSuggestionID = nil }
        .onChange(of: model.filterState) { _, _ in selectedSuggestionID = nil }
        .onChange(of: model.sidebarSelection) { _, _ in selectedSuggestionID = nil }
    }

    private var searchInput: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Surface.textSecondary)
                .accessibilityHidden(true)
            ToolbarSearchField(
                text: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
                isFocused: $isSearchFocused,
                onSubmit: { submitSearch() },
                prompt: String(localized: "searchMediaPlaceholder", defaultValue: "搜索素材名称、备注、项目或标签"),
                identifier: "libraryToolbarSearch",
                onCancelEmpty: { dismissWorkspacePanel() },
                onMoveSuggestion: { moveSearchSuggestion($0) }
            )
            if !model.grid.searchText.isEmpty {
                Button {
                    let query = model.grid.searchText
                    let conditions = isSearchingMedia ? PhotoSearch.removingKeywords(from: query) : ""
                    model.grid.setSearchTextImmediately(conditions == query ? "" : conditions)
                    isSearchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Surface.textSecondary)
                        .frame(width: LayoutMetrics.controlHeight, height: LayoutMetrics.controlHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.clearSearch)
                .accessibilityIdentifier("searchClearWords")
                .help(Copy.clearSearch)
            }
        }
        .frame(maxWidth: .infinity).frame(height: LayoutMetrics.navigationHeight).padding(.horizontal, Spacing.sm)
        .modifier(FieldSurface(focused: isSearchFocused))
    }

    private var isSearchingMedia: Bool {
        model.sidebarSelection != .albums && model.sidebarSelection != .tags
    }

    private enum SearchSuggestion: Identifiable {
        case photo(Photo), folder(Folder), tag(Tag)
        var id: String {
            switch self {
            case .photo(let photo): "photo-\(photo.id)"
            case .folder(let folder): "folder-\(folder.id)"
            case .tag(let tag): "tag-\(tag.id)"
            }
        }
        var title: String {
            switch self {
            case .photo(let photo): photo.filename
            case .folder(let folder): folder.name
            case .tag(let tag): tag.name
            }
        }
        var symbol: String {
            switch self {
            case .folder: "folder"
            case .tag: "tag"
            case .photo(let photo):
                switch LibraryMediaKind.candidate(for: photo.fileURL) {
                case .video: "film"
                case .audio: "waveform"
                case .document: "doc.text"
                case .webLink: "globe"
                default: "photo"
                }
            }
        }
        var typeName: String {
            switch self {
            case .folder: String(localized: "searchSuggestionProject", defaultValue: "项目")
            case .tag: String(localized: "searchSuggestionTag", defaultValue: "标签")
            case .photo(let photo): LibraryMediaKind.candidate(for: photo.fileURL)?.sidebarTitle ?? String(localized: "searchSuggestionMedia", defaultValue: "素材")
            }
        }
    }

    private var searchSuggestionItems: [SearchSuggestion] {
        let query = model.grid.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (!query.isEmpty || (isSearchingMedia && model.filterState.isActive)),
              model.grid.searchText == model.grid.presentedSearchText else { return [] }
        if model.sidebarSelection == .albums {
            return model.grid.folders.filter { $0.name.localizedCaseInsensitiveContains(query) }.prefix(5).map { .folder($0) }
        }
        if model.sidebarSelection == .tags {
            return model.grid.allTags.filter { $0.name.localizedCaseInsensitiveContains(query) }.prefix(5).map { .tag($0) }
        }
        return model.grid.visiblePhotos.prefix(5).map { .photo($0) }
    }

    @ViewBuilder private var searchSuggestions: some View {
        if model.grid.searchText != model.grid.presentedSearchText {
            EmptyView()
        } else if searchSuggestionItems.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                FeedbackPlaceholder(
                    title: String(localized: "searchNoSuggestions", defaultValue: "没有匹配结果。试试其他关键词或移除筛选条件。"),
                    symbol: "magnifyingglass"
                )
                    .accessibilityIdentifier("searchSuggestionsEmpty")
            }
        } else {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(String(localized: "searchSuggestions", defaultValue: "匹配结果"))
                    .font(Typography.caption.weight(.semibold)).foregroundStyle(Surface.textSecondary)
                    .padding(.bottom, Spacing.xs)
                ForEach(Array(searchSuggestionItems.enumerated()), id: \.element.id) { index, suggestion in
                    Button { openSearchSuggestion(suggestion) } label: {
                        HStack(spacing: Spacing.sm) {
                            Image(systemName: suggestion.symbol).frame(width: 22)
                            Text(suggestion.title).foregroundStyle(Surface.textPrimary).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Spacing.sm).frame(maxWidth: .infinity, minHeight: LayoutMetrics.navigationHeight, alignment: .leading)
                        .choiceSurface(RoundedRectangle(cornerRadius: Radius.sm), selected: selectedSuggestionID == suggestion.id)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.sm)))
                    .accessibilityLabel("\(suggestion.typeName)，\(suggestion.title)")
                    .accessibilityValue(selectedSuggestionID == suggestion.id ? String(localized: "searchSuggestionSelected", defaultValue: "已选中") : "")
                    .accessibilityHint(String(localized: "searchSuggestionOpenHint", defaultValue: "按下打开"))
                    .accessibilityIdentifier("searchSuggestion-\(index)")
                }
            }
        }
    }

    private func moveSearchSuggestion(_ direction: Int) -> Bool {
        let suggestions = searchSuggestionItems
        guard let id = SearchSuggestionNavigation.move(current: selectedSuggestionID, ids: suggestions.map(\.id), direction: direction),
              let index = suggestions.firstIndex(where: { $0.id == id }) else { return false }
        guard selectedSuggestionID != id else { return true }
        selectedSuggestionID = id
        let suggestion = suggestions[index]
        AccessibilityAnnouncement.post(String.localizedStringWithFormat(
            String(localized: "searchSuggestionAnnouncement", defaultValue: "%@，%@，第 %lld 项，共 %lld 项"),
            suggestion.typeName, suggestion.title, index + 1, suggestions.count
        ))
        return true
    }

    private func submitSearch() {
        let suggestions = searchSuggestionItems
        if let id = selectedSuggestionID, let suggestion = suggestions.first(where: { $0.id == id }) {
            openSearchSuggestion(suggestion)
        } else { applySearch() }
    }

    private func openSearchSuggestion(_ suggestion: SearchSuggestion) {
        model.grid.recordRecentSearch(model.grid.searchText)
        selectedSuggestionID = nil
        dismissWorkspacePanel()
        switch suggestion {
        case .photo(let photo): _ = model.grid.enterImmersive(photo)
        case .folder(let folder):
            model.grid.setSearchTextImmediately("")
            model.setSidebarSelection(.folder(folder.id))
        case .tag(let tag):
            model.grid.setSearchTextImmediately("")
            model.setSidebarSelection(.tag(tag.id))
        }
    }

    private var searchResultDescription: String {
        let query = model.grid.presentedSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if model.sidebarSelection == .albums {
            let count = model.grid.folders.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }.count
            return String.localizedStringWithFormat(String(localized: "searchProjectCount", defaultValue: "%lld 个项目"), count)
        }
        if model.sidebarSelection == .tags {
            let count = model.grid.allTags.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }.count
            return String.localizedStringWithFormat(String(localized: "searchTagCount", defaultValue: "%lld 个标签"), count)
        }
        return String.localizedStringWithFormat(String(localized: "searchResultCount", defaultValue: "%lld 项素材"), model.grid.visiblePhotos.count)
    }

    private var searchActiveConditions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xsPlus) {
                ForEach(model.grid.folders.filter { model.filterState.folders.contains($0.id) }, id: \.id) { folder in
                    searchCondition(folder.name) { var filter = model.filterState; filter.folders.remove(folder.id); model.setFilterState(filter) }
                }
                ForEach(Array(model.filterState.missingProjectIDs(available: Set(model.grid.folders.map(\.id))).enumerated()), id: \.element) { index, id in
                    searchCondition(String.localizedStringWithFormat(String(localized: "filterMissingProjectNumber", defaultValue: "不可用项目 %lld"), index + 1)) { var filter = model.filterState; filter.folders.remove(id); model.setFilterState(filter) }
                }
                ForEach(model.grid.allTags.filter { model.filterState.tags.contains($0.id) }, id: \.id) { tag in
                    searchCondition("#" + tag.name) { var filter = model.filterState; filter.tags.remove(tag.id); model.setFilterState(filter) }
                }
                ForEach(Array(model.filterState.missingTagIDs(available: Set(model.grid.allTags.map(\.id))).enumerated()), id: \.element) { index, id in
                    searchCondition(String.localizedStringWithFormat(String(localized: "filterMissingTagNumber", defaultValue: "不可用标签 %lld"), index + 1)) { var filter = model.filterState; filter.tags.remove(id); model.setFilterState(filter) }
                }
                if model.filterState.tags.count > 1 && model.filterState.tagMatchMode == .all {
                    searchCondition(String(localized: "filterTagModeAll", defaultValue: "标签：全部匹配")) { var filter = model.filterState; filter.tagMatchMode = .any; model.setFilterState(filter) }
                }
                if model.filterState.minRating > 0 {
                    searchCondition("≥ \(model.filterState.minRating) ★") { var filter = model.filterState; filter.remove(.rating); model.setFilterState(filter) }
                }
                if model.filterState.unratedOnly {
                    searchCondition(String(localized: "filterUnrated", defaultValue: "未评分")) { var filter = model.filterState; filter.remove(.rating); model.setFilterState(filter) }
                }
                ForEach(LibraryMediaKind.allCases.filter { model.filterState.mediaKinds.contains($0) }, id: \.rawValue) { kind in
                    searchCondition(kind.sidebarTitle) { var filter = model.filterState; filter.setMediaKindOption(kind, selected: false); model.setFilterState(filter) }
                }
                ForEach(PhotoColorLabelPresentation.labels.filter { model.filterState.colorLabels.contains($0.value ?? "none") }) { label in
                    searchCondition(label.name) { var filter = model.filterState; filter.colorLabels.remove(label.value ?? "none"); model.setFilterState(filter) }
                }
                if let range = model.filterState.sizeRange {
                    searchCondition(range.title) { var filter = model.filterState; filter.sizeRange = nil; model.setFilterState(filter) }
                }
                ForEach(DocumentFormat.allCases.filter { model.filterState.documentFormats.contains($0) }, id: \.rawValue) { format in
                    searchCondition(format.title) { var filter = model.filterState; filter.documentFormats.remove(format); model.setFilterState(filter) }
                }
                if let date = model.filterState.importDateDescription {
                    searchCondition(date) { var filter = model.filterState; filter.remove(.importDate); model.setFilterState(filter) }
                }
                ForEach(Array(model.grid.searchText.split(separator: " ").enumerated()), id: \.offset) { _, raw in
                    let token = String(raw)
                    if token.hasPrefix("type:"), let kind = LibraryMediaKind(rawValue: String(token.dropFirst(5))) {
                        searchCondition(kind.sidebarTitle) { setSearchToken(prefix: "type:", value: nil) }
                    } else if token.hasPrefix("color:") {
                        let color = String(token.dropFirst(6))
                        searchCondition(PhotoColorLabelPresentation.name(for: color == "none" ? nil : color)) { setSearchToken(prefix: "color:", value: nil) }
                    }
                }
            }
        }.fixedSize(horizontal: false, vertical: true)
    }

    private func searchCondition(_ title: String, remove: @escaping () -> Void) -> some View {
        Button(action: remove) { Label(title, systemImage: "xmark.circle.fill").font(Typography.caption).padding(.horizontal, Spacing.sm).padding(.vertical, Spacing.xs).background(Surface.hover, in: Capsule()) }
            .buttonStyle(InspectorButtonStyle(shape: Capsule())).help(String(localized: "searchRemoveCondition", defaultValue: "移除此条件"))
    }

    private func setSearchToken(prefix: String, value: String?) {
        var words = model.grid.searchText.split(whereSeparator: \.isWhitespace).map(String.init).filter { !$0.lowercased().hasPrefix(prefix) }
        if let value { words.append(prefix + value) }
        model.grid.setSearchTextImmediately(words.joined(separator: " "))
    }

    private func applySearch() {
        model.grid.setSearchTextImmediately(model.grid.searchText)
        model.grid.recordRecentSearch(model.grid.searchText)
        dismissWorkspacePanel()
    }
}
