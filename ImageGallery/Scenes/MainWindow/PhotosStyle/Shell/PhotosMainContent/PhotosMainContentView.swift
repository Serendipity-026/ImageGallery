import Foundation
import SwiftUI

nonisolated enum SearchSuggestionNavigation {
    static func move(current: String?, ids: [String], direction: Int) -> String? {
        guard !ids.isEmpty, direction != 0 else { return nil }
        let index: Int
        if let current, let previous = ids.firstIndex(of: current) {
            index = min(max(previous + (direction > 0 ? 1 : -1), 0), ids.count - 1)
        } else {
            index = direction > 0 ? 0 : ids.count - 1
        }
        return ids[index]
    }
}

struct PhotosMainContentView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool
    @Binding var showingSearch: Bool
    @Binding var isSearchFocused: Bool
    @FocusState private var isCreationFocused: Bool
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    /// Each sidebar scope owns its own return point. Keeping this scene-local
    /// avoids changing the library schema while still restoring places after
    /// a window is hidden, reopened, or the user returns from Viewer.
    @SceneStorage("photosMain.scrollAnchorsByContext") var storedScrollAnchors = ""

    @State private var renameTarget: Photo?
    @State private var renameDraft = ""
    @State private var showingRename = false
    @State private var selectedSuggestionID: String?
    @State var sharedTransition = PhotoViewerTransitionState()
    @State var sharedTransitionTask: Task<Void, Never>?
    /// 飞行进度（0=缩略图，1=大图）与覆盖层透明度，由宿主用 driveProgress
    /// 手动逐帧驱动（每 16ms 直接设值）。不用隐式动画——它们在 @Observable +
    /// 覆盖层跨层结构里值直接落位，是历次「闪 / 瞬切」的根源。
    @State var flightProgress: CGFloat = 0
    @State var overlayOpacity: Double = 0
    /// 飞行期间隐藏查看器；落位后先完整显示，再让上方覆盖层淡出。
    @State var viewerOpacity: Double = 1
    /// 列表没有可查询的可见行，由每一行自己登记位置。
    @State var listTransitionSources = PhotoListTransitionSources()
    /// 本次关闭是否已经由 `exitViewer()` 决策。`onChange` 的兜底路径靠它
    /// 让开，避免把已经选好的方向（淡出）翻回飞回旧位置。
    @State var isExitPrepared = false

    @ViewBuilder
    private var centeredWorkspacePanel: some View {
        if model.grid.showingNewFolderAlert || model.grid.showingNewTagAlert || showingSearch {
            ZStack {
                Color.black.opacity(0.12)
                    .contentShape(Rectangle())
                    .onTapGesture { dismissWorkspacePanel() }
                VStack(alignment: .leading, spacing: 12) {
                    if model.grid.showingNewFolderAlert {
                        Text(Copy.newFolder).font(Typography.headline)
                        Text(Copy.newFolderPrompt).font(Typography.caption).foregroundStyle(Surface.textSecondary)
                        TextField(Copy.folderNamePlaceholder, text: Binding(
                            get: { model.grid.newFolderName }, set: { model.grid.newFolderName = $0 }
                        ))
                        .focused($isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        creationButtons
                    } else if model.grid.showingNewTagAlert {
                        Text(Copy.newTag).font(Typography.headline)
                        TextField(Copy.tagNamePlaceholder, text: Binding(
                            get: { model.grid.newTagName }, set: { model.grid.newTagName = $0 }
                        ))
                        .focused($isCreationFocused)
                        .onSubmit { confirmWorkspaceCreation() }
                        creationButtons
                    } else {
                        searchPanelContent
                    }
                }
                .padding(20)
                .frame(width: showingSearch ? 460 : 360, alignment: .leading)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .shadow(color: Elevation.elevated.color, radius: Elevation.elevated.radius, x: Elevation.elevated.x, y: Elevation.elevated.y)
                .task {
                    await Task.yield()
                    if model.grid.showingNewFolderAlert || model.grid.showingNewTagAlert {
                        isCreationFocused = true
                    } else {
                        isSearchFocused = true
                    }
                }
                .onCommand(Selector(("undo:"))) {
                    (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.undo()
                }
                .onCommand(Selector(("redo:"))) {
                    (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.redo()
                }
                .onExitCommand { dismissWorkspacePanel() }
            }
        }
    }

    private var searchPanelContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(Copy.search).font(Typography.headline)
                Spacer()
                Button { dismissWorkspacePanel() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain).help(String(localized: "searchClose", defaultValue: "关闭搜索"))
                    .accessibilityLabel(String(localized: "searchClose", defaultValue: "关闭搜索"))
            }
            ToolbarSearchField(
                text: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
                isFocused: $isSearchFocused,
                onSubmit: { submitSearch() },
                prompt: String(localized: "searchMediaPlaceholder", defaultValue: "搜索素材名称、备注、项目或标签"),
                identifier: "libraryToolbarSearch",
                onCancelEmpty: { dismissWorkspacePanel() },
                onMoveSuggestion: { moveSearchSuggestion($0) }
            )
            .frame(maxWidth: .infinity).frame(height: 34).padding(.horizontal, 9)
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Surface.textSecondary.opacity(0.3)))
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
            HStack(spacing: 8) {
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
                    ForEach(model.grid.folders) { folder in
                        Button { var filter = model.filterState; if !filter.folders.insert(folder.id).inserted { filter.folders.remove(folder.id) }; model.setFilterState(filter) } label: {
                            Label(folder.name, systemImage: model.filterState.folders.contains(folder.id) ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
                Menu(String(localized: "searchTags", defaultValue: "标签")) {
                    if model.grid.allTags.isEmpty { Text(String(localized: "searchNoTags", defaultValue: "没有标签")) }
                    ForEach(model.grid.allTags) { tag in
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
            searchActiveConditions
            }
            if !model.grid.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (isSearchingMedia && model.filterState.isActive) {
                searchSuggestions
            } else if !model.grid.recentSearches.isEmpty {
                HStack {
                    Text(String(localized: "recentSearches", defaultValue: "最近搜索")).font(Typography.caption.weight(.semibold))
                    Spacer()
                    Button(String(localized: "clearRecentSearches", defaultValue: "清空最近搜索")) { model.grid.recentSearches.removeAll() }.buttonStyle(.plain).foregroundStyle(Surface.textSecondary)
                }.font(Typography.caption)
                ForEach(Array(model.grid.recentSearches.prefix(5)), id: \.self) { query in
                    HStack {
                        Button { model.grid.setSearchTextImmediately(query); applySearch() } label: { Label(query, systemImage: "clock.arrow.circlepath").lineLimit(1) }
                            .buttonStyle(.plain)
                        Spacer()
                        Button { model.grid.recentSearches.removeAll { $0 == query } } label: { Image(systemName: "xmark") }
                            .buttonStyle(.plain).help(String(localized: "searchRemoveRecent", defaultValue: "移除最近搜索"))
                    }.font(Typography.caption)
                }
            }
        }
        .onChange(of: model.grid.searchText) { _, _ in selectedSuggestionID = nil }
        .onChange(of: model.filterState) { _, _ in selectedSuggestionID = nil }
        .onChange(of: model.sidebarSelection) { _, _ in selectedSuggestionID = nil }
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
            VStack(alignment: .leading, spacing: 8) {
                Text(String(localized: "searchNoSuggestions", defaultValue: "没有匹配结果。试试其他关键词或移除筛选条件。"))
                    .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                    .accessibilityIdentifier("searchSuggestionsEmpty")
                HStack(spacing: 12) {
                    if isSearchingMedia ? !PhotoSearch.removingConditions(from: model.grid.searchText).isEmpty : !model.grid.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button(String(localized: "searchClearWords", defaultValue: "清除搜索词")) {
                            let text = isSearchingMedia ? PhotoSearch.removingKeywords(from: model.grid.searchText) : ""
                            model.grid.setSearchTextImmediately(text)
                            isSearchFocused = true
                        }.accessibilityIdentifier("searchClearWords")
                    }
                    if isSearchingMedia && (model.filterState.isActive || !PhotoSearch.removingKeywords(from: model.grid.searchText).isEmpty) {
                        Button(String(localized: "searchClearConditions", defaultValue: "清除筛选条件")) {
                            let text = PhotoSearch.removingConditions(from: model.grid.searchText)
                            model.setFilterState(.empty)
                            model.grid.setSearchTextImmediately(text)
                            isSearchFocused = true
                        }.accessibilityIdentifier("searchClearConditions")
                    }
                }.controlSize(.small)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "searchSuggestions", defaultValue: "匹配结果"))
                    .font(Typography.caption.weight(.semibold)).foregroundStyle(Surface.textSecondary)
                    .padding(.bottom, 4)
                ForEach(Array(searchSuggestionItems.enumerated()), id: \.element.id) { index, suggestion in
                    Button { openSearchSuggestion(suggestion) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: suggestion.symbol).frame(width: 22)
                            Text(suggestion.title).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                        .background(selectedSuggestionID == suggestion.id ? Surface.hover : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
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
            HStack(spacing: 6) {
                ForEach(model.grid.folders.filter { model.filterState.folders.contains($0.id) }) { folder in
                    searchCondition(folder.name) { var filter = model.filterState; filter.folders.remove(folder.id); model.setFilterState(filter) }
                }
                ForEach(Array(model.filterState.missingProjectIDs(available: Set(model.grid.folders.map(\.id))).enumerated()), id: \.element) { index, id in
                    searchCondition(String.localizedStringWithFormat(String(localized: "filterMissingProjectNumber", defaultValue: "不可用项目 %lld"), index + 1)) { var filter = model.filterState; filter.folders.remove(id); model.setFilterState(filter) }
                }
                ForEach(model.grid.allTags.filter { model.filterState.tags.contains($0.id) }) { tag in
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
                ForEach(PhotoShape.allCases.filter { model.filterState.shapes.contains($0) }) { shape in
                    searchCondition(shape.label) { var filter = model.filterState; filter.shapes.remove(shape); model.setFilterState(filter) }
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
        Button(action: remove) { Label(title, systemImage: "xmark.circle.fill").font(Typography.caption).padding(.horizontal, 8).padding(.vertical, 4).background(.quaternary, in: Capsule()) }
            .buttonStyle(.plain).help(String(localized: "searchRemoveCondition", defaultValue: "移除此条件"))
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

    private var creationButtons: some View {
        HStack {
            Spacer()
            Button(Copy.cancel) { dismissWorkspacePanel() }
                .keyboardShortcut(.cancelAction)
            Button(Copy.create) { confirmWorkspaceCreation() }
                .keyboardShortcut(.defaultAction)
        }
    }

    private func dismissWorkspacePanel() {
        model.grid.showingNewFolderAlert = false
        model.grid.showingNewTagAlert = false
        model.grid.newFolderName = ""
        model.grid.newTagName = ""
        isSearchFocused = false
        selectedSuggestionID = nil
        showingSearch = false
    }

    private func confirmWorkspaceCreation() {
        if model.grid.showingNewFolderAlert {
            model.grid.showingNewFolderAlert = false
            model.createFolderFromAlert()
            model.grid.newFolderName = ""
        } else if model.grid.showingNewTagAlert {
            model.grid.showingNewTagAlert = false
            model.createTagFromAlert()
            model.grid.newTagName = ""
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 拆成两层：ZStack 本身已经够复杂，再叠 overlay/environment
            // 会让类型检查超时，也会顶到视图复杂度门禁。
            browsingLayer(isViewerPresented: isViewerPresented)
                .overlay { sharedTransitionOverlay }
                .overlay { centeredWorkspacePanel }
                .environment(sharedTransition)
        }
        .alert(Copy.renamePhotoTitle, isPresented: $showingRename) {
            TextField(Copy.inspectorLabelFilename, text: $renameDraft)
            Button(Copy.cancel, role: .cancel) { renameTarget = nil }
            Button(Copy.rename) {
                if let photo = renameTarget, !model.grid.renamePhoto(photo, baseName: renameDraft) {
                    model.showToast(String(localized: "photoRenameInvalidOrExists", defaultValue: "名称无效、文件已存在或重命名失败"), type: .error)
                }
                renameTarget = nil
            }
        } message: {
            Text(String(localized: "photoRenamePreservesExtension", defaultValue: "输入新名称，文件扩展名将保持不变。"))
        }
        // One content canvas for the whole page: the library surfaces and the
        // viewer share the same matte so the window toolbar always reads as a
        // separate, lighter layer above the content.
        .background(Surface.contentCanvas)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Surface.separator)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
        .animation(
            Animations.resolved(Animations.emptyStateReveal, reduceMotion: reduceMotion),
            value: isLibraryEmptyStatePresented
        )
        .onChange(of: isViewerPresented) { _, presented in
            if presented {
                beginSharedElementTransition()
            } else {
                cancelSharedElementTransition()
            }
        }
        .onChange(of: model.grid.showingNewFolderAlert) { _, isPresented in
            if isPresented { isSearchFocused = false; showingSearch = false; isCreationFocused = true }
        }
        .onChange(of: model.grid.showingNewTagAlert) { _, isPresented in
            if isPresented { isSearchFocused = false; showingSearch = false; isCreationFocused = true }
        }
        .onChange(of: model.grid.immersivePhotoID) { _, photoID in
            // 翻页或点胶片带：上一张的飞行图必须立刻退场，否则会盖在新照片上。
            //
            // 退出时这里也会变成 nil，但那是关闭流程，不是换照片 —— 此时
            // 反向飞行刚刚准备好，把状态清掉等于让退出动画消失。
            guard let photoID else { return }
            if let sourceID = sharedTransition.source?.photoID, sourceID != photoID {
                sharedTransitionTask?.cancel()
                resetTransitionAnimation()
            }
            sharedTransition.invalidate(ifNot: photoID)
        }
        .onAppear {
            restoreBrowsingAnchorIfNeeded()
        }
        .onChange(of: model.sidebarSelection) { _, newSelection in
            restoreBrowsingAnchor(for: newSelection)
            // 反向飞行途中换了侧栏：那一格已经被别的照片占据，继续飞过去
            // 会落在别人身上。
            if sharedTransition.isReversing {
                sharedTransitionTask?.cancel()
                sharedTransition.reset()
                resetTransitionAnimation()
            }
        }
        .task(id: model.grid.selection.singleSelectedID) {
            guard let id = model.grid.selection.singleSelectedID,
                  let photo = model.grid.visiblePhotos.first(where: { $0.id == id }) else { return }
            let url = photo.fileURL
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            _ = await ImageLoader.loadImageAsync(at: url,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize, priority: .prefetch)
        }
        .onChange(of: model.grid.scrollAnchorPhotoID) { _, newValue in
            guard let newValue else { return }
            storeBrowsingAnchor(newValue, for: model.sidebarSelection)
        }
    }

    func requestRename(_ photo: Photo) {
        renameTarget = photo
        renameDraft = photo.fileURL.deletingPathExtension().lastPathComponent
        showingRename = true
    }

    /// 网格/列表与查看器的叠放关系。查看器是覆盖层，底层浏览内容保持挂载，
    /// 返回时不需要重建 NSCollectionView。
    private func browsingLayer(isViewerPresented: Bool) -> some View {
        let hidesBrowsingContent = isViewerPresented || isLibraryEmptyStatePresented
        return ZStack {
            // Keep the native collection/list instance mounted while Viewer is
            // presented. Recreating NSCollectionView on dismissal first drew
            // its default offset and then scrolled the selected item into view,
            // which caused both the flash and the apparent thumbnail jump.
            contentModeView
                // An empty-state presentation replaces browsing content just
                // as completely as Viewer does. Keep the retained grid/list
                // mounted for a smooth return, but remove it from pointer,
                // keyboard and VoiceOver traversal while its visible
                // replacement owns the page.
                .allowsHitTesting(!hidesBrowsingContent && !sharedTransition.isReversing)
                .accessibilityHidden(hidesBrowsingContent)
                .environment(listTransitionSources)

            if isLibraryEmptyStatePresented {
                libraryEmptyState
                    .transition(.opacity)
                    .zIndex(1)
            }

            if isViewerPresented {
                // 背景单独一层：飞行期间查看器内容要让位给覆盖层，但画布不能
                // 跟着一起透明，否则缩略图会飞在网格上，背景消失得很突兀。
                Surface.contentCanvas
                    .zIndex(1)

                // 飞行期间为 0：此刻屏幕上只能有覆盖层那一份像素。否则看到的
                // 是「大图已经画好，另有一张小图叠在上面飞」——两个东西。
                immersivePhotoStack
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Surface.contentCanvas)
                    .opacity(viewerOpacity)
                    .allowsHitTesting(!sharedTransition.isFlying)
                    .zIndex(2)
            }
        }
    }

    /// 飞行中的那张图盖在查看器之上：它是从缩略图带过来的同一份像素，
    /// 用来遮住查看器自己的加载态和落位，避免「白一下」。
    ///
    /// 常驻挂载而不是按需插入：`ScreenRectReader` 要等一次 layout 才量得出
    /// 容器屏幕矩形，按需插入时第一帧量到的是 `.zero`，图会从窗口左上角
    /// 飞进来。常驻之后，打开的那一瞬间它已经知道自己在哪里。
    private var sharedTransitionOverlay: some View {
        PhotoViewerSharedTransitionOverlay(
            state: sharedTransition,
            // 双击时已经算好的起点，在查看器挂载之前不能画，
            // 否则图会孤零零浮在网格上。
            isVisible: isViewerPresented || sharedTransition.isReversing || sharedTransition.isDissolving,
            flightProgress: flightProgress,
            overlayOpacity: overlayOpacity
        )
    }

    private var immersivePhotoStack: some View {
        ImmersivePhotoStackWrapper(
            immersiveBinding: Binding(get: { model.grid.immersivePhotoID }, set: { model.grid.immersivePhotoID = $0 }),
            snapshot: model.grid.immersivePhotos,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            albumNamesByPhotoID: model.grid.albumNamesByPhotoID,
            albums: model.grid.folders,
            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
            tags: model.grid.allTags,
            commandTokens: photoDetailCommands,
            isInspectorPresented: $isViewerInspectorPresented,
            presentationContext: model.sidebarSelection == .recentlyDeleted ? .recentlyDeleted : .library,
            onDismiss: { exitViewer() },
            onPrevious: { model.grid.goPrev() },
            onNext: { model.grid.goNext() },
            onDelete: { photo in
                if model.sidebarSelection == .recentlyDeleted {
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.requestPermanentDeleteSelected()
                } else {
                    // 照片被删掉了，没有可以飞回去的格子。
                    sharedTransitionTask?.cancel()
                    sharedTransition.reset()
                    resetTransitionAnimation()
                    model.immersiveDelete(photo: photo)
                    model.grid.exitImmersive()
                }
            },
            onRestore: { photo in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.restoreSelectedFromTrash()
            },
            onError: { message in model.showToast(message, type: .error) },
            onRename: { requestRename($0) },
            onRating: { photo, rating in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetRating(rating)
            },
            onSetColorLabel: { photo, color in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetColorLabel(color)
            },
            onUpdateNote: { photo, note in
                model.grid.updateNote(for: photo, to: note)
            },
            onUpdateCaptureDate: { photo, date in
                model.grid.updateCaptureDate(for: photo, to: date)
            },
            onSetTagMembership: { photo, tag, shouldContain in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            onSetAlbumMembership: { photo, album, shouldContain in
                model.grid.setAlbumMembership(for: [photo], album: album, shouldBelong: shouldContain)
            }
        )
    }

    @ViewBuilder
    private var contentModeView: some View {
        if model.grid.filterDuplicates {
            DuplicateReviewView(model: model)
        } else if model.sidebarSelection == .albums {
            AlbumOverviewView(
                albums: model.grid.folders,
                photosByID: model.grid.overviewPhotosByID,
                photoIDsByAlbumID: model.grid.photoIDsByAlbumID,
                settings: model.settings,
                searchText: model.grid.searchText,
                onOpenAlbum: { model.sidebarSelection = .folder($0) },
                onCreateAlbum: {
                    model.grid.newFolderName = ""
                    model.grid.newFolderParentID = nil
                    model.grid.showingNewFolderAlert = true
                },
                onRenameAlbum: { model.prepareRenameFolder($0) }
            )
        } else if model.sidebarSelection == .tags {
            TagOverviewView(
                tags: model.grid.allTags,
                activePhotoCountByTagID: model.grid.activePhotoCountByTagID,
                onOpenTag: { model.sidebarSelection = .tag($0) },
                onCreateTag: {
                    model.grid.newTagName = ""
                    model.grid.showingNewTagAlert = true
                },
                onRenameTag: { model.prepareRenameTag($0) },
                onDeleteTag: { model.deleteTag($0) },
                onMergeTag: { model.mergeTag($0, into: $1) },
                searchText: model.grid.searchText
            )
        } else {
            switch model.viewMode {
            case .grid:
                gridView
            case .list:
                listView
            @unknown default:
                gridView
            }
        }
    }

    var isViewerPresented: Bool {
        mode.contentMode == .viewer
    }
}
