//
//  MainSplitView.swift
//  ImageGallery
//
//  两列布局：侧栏 / 内容。
//  V3.5.17：从 ContentView.swift 拆出。
//
//  V6.95.4 (visual V-2.1): toolbar SF Symbol weight 分层 + hover 反馈
//   之前 7 button 全用 .iconOnly 默认渲染, hover 跟 resting 视觉无差异
//   加 toolbarSymbolButton() modifier: .symbolRenderingMode(.hierarchical)
//   + .fontWeight(.regular) baseline, hover 时 SwiftUI 自动 weight 切换通过 onHover
//   Photos.app 真版 toolbar 行为: resting = regular, hover = medium (fontWeight)
//
//
//  V6.62: NavigationSplitView 改造
//   - 用 NavigationSplitView 替代自定义 HStack + ColumnDragHandle
//   - NavigationSplitView 原生管理：
//     * 侧边栏显隐（工具栏 sidebar.leading 按钮 + ⌘⌥S）
//     * 列宽拖拽调整
//     * 侧边栏进出动画
//
//  V6.95.1 (Part 6): 删 Detail 列 — 单图详情已迁 ImmersivePhotoView 右列 (i 键 toggle)
//   - 删 Detail: View 泛型 / @Binding var showDetail / detail: () -> Detail 参数
//   - NavigationSplitView 三栏 → 两栏 (sidebar + content)
//   - showDetail 接线由 MainSplitView 完整移除 (ImageGalleryApp ⌘I/⌘⌃D 菜单 Toggle 同步删)
//
//  子视图通过 @ViewBuilder 闭包传入，由 ContentView 在调用处构造。
//

import SwiftUI
import UniformTypeIdentifiers

// V6.95.4 (visual V-2.1+V-2.4): toolbar button SF Symbol weight + hover 反馈
//   Photos.app 真版 toolbar button 行为 (macOS Sonoma+ 实测):
//     - resting:  .regular weight + 透明 bg
//     - hover:    .medium weight  + 0.06 opacity 淡灰圆角底
//     - pressed:  .medium weight  + 0.10 opacity 圆角底 + 0.85 label opacity
//   .symbolRenderingMode(.hierarchical) 让 SF Symbol 走 accent 透明度色阶
//
//   实现: ButtonStyle 统一管理 configuration + hover 状态, 7 个 toolbar button
//   共享 1 个 style — 避免每个 button 写 onHover, 也避免 @State 重复创建
//   reduce motion 时跳过 weight/bg 切换 (Animations.standard/press 自动检查)
struct ToolbarButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let bgOpacity: Double = configuration.isPressed ? 0.10 : (isHovered ? 0.06 : 0.0)
        return configuration.label
            .labelStyle(.iconOnly)
            .symbolRenderingMode(.hierarchical)
            .fontWeight(isHovered ? .medium : .regular)
            .padding(Spacing.xs)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(Color.primary.opacity(bgOpacity))
            )
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .contentShape(Rectangle())
            .animation(Animations.standard, value: isHovered)
            .animation(Animations.press, value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

extension Button {
    /// V6.95.4: toolbar 7 button 统一走 ToolbarButtonStyle
    ///   - 集中管理 hover 切 weight (P1-1 视觉锤)
    ///   - pressed 状态 0.7 opacity 反馈 (Photos.app 真版)
    ///   - 调用方仍写 .toolbarSymbolButton(), 内部实现换成 ButtonStyle
    func toolbarSymbolButton() -> some View {
        self.buttonStyle(ToolbarButtonStyle())
    }
}

/// V6.62: SwiftUI 工具栏动作合集 — 替代 AppKit NSToolbar 回调链
/// V6.74.5: 删 onToggleDetail — 用户不要 toolbar 上 ⓘ 按钮, 详情面板走 ⌘I/⌘⌃D 菜单 Toggle
/// V6.95.0: 删所有 `= {}` 默认闭包 — 默认空闭包掩盖未注入 bug (toolbar 按钮点了无响应). 调用方全传参.
struct ToolbarActions {
    var onImport: () -> Void
    var onExport: () -> Void
    var onDelete: () -> Void
    var onQuickLook: () -> Void
    var onToggleFilter: () -> Void
    var onToggleSortDirection: () -> Void
}

struct MainSplitView<Sidebar: View, Center: View>: View {
    /// V6.62: SwiftUI 工具栏动作
    let toolbarActions: ToolbarActions
    
    @Binding var searchText: String
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var thumbnailSize: Double
    @Binding var filterState: FilterState
    @Binding var selectionEmpty: Bool
    @Binding var selectionSingle: Bool
    @Binding var importProgress: Double
    @Binding var recentSearches: [String]
    // V6.74.4: onSearchSubmit 闭包 — 用户回车时调, ContentView 注入 { model.grid.recordRecentSearch($0) }
    let onSearchSubmit: (String) -> Void
    let allFolders: [Folder]
    let allTags: [Tag]
    @State private var showingFilter = false
    // V6.95.3 (visual V-1.1): colorScheme 注入 — popover row 选中态走 Surface.selected(for:)
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingSortPopover = false
    @State private var showingViewPopover = false
    @Binding var isDropTargeted: Bool
    @Binding var isBoxSelecting: Bool

    let onDrop: ([NSItemProvider]) -> Bool
    let sidebar: Sidebar
    let center: Center

    init(
        isDropTargeted: Binding<Bool>,
        isBoxSelecting: Binding<Bool>,
        onDrop: @escaping ([NSItemProvider]) -> Bool,
        toolbarActions: ToolbarActions,
        searchText: Binding<String> = .constant(""),
        sortOption: Binding<SortOption> = .constant(.importedAtDesc),
        viewMode: Binding<ViewMode> = .constant(.grid),
        thumbnailSize: Binding<Double> = .constant(200),
        filterState: Binding<FilterState> = .constant(.empty),
        selectionEmpty: Binding<Bool> = .constant(true),
        selectionSingle: Binding<Bool> = .constant(false),
        importProgress: Binding<Double> = .constant(0),
        recentSearches: Binding<[String]> = .constant([]),
        onSearchSubmit: @escaping (String) -> Void = { _ in },
        allFolders: [Folder] = [],
        allTags: [Tag] = [],
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder center: () -> Center
    ) {
        self.toolbarActions = toolbarActions
        self._searchText = searchText
        self._sortOption = sortOption
        self._viewMode = viewMode
        self._thumbnailSize = thumbnailSize
        self._filterState = filterState
        self._selectionEmpty = selectionEmpty
        self._selectionSingle = selectionSingle
        self._importProgress = importProgress
        self._recentSearches = recentSearches
        self.onSearchSubmit = onSearchSubmit
        self.allFolders = allFolders
        self.allTags = allTags
        self._isDropTargeted = isDropTargeted
        self._isBoxSelecting = isBoxSelecting
        self.onDrop = onDrop
        self.sidebar = sidebar()
        self.center = center()
    }

    // V6.84: toolbar items 抽成 @ToolbarContentBuilder computed — 减少 body 链 type-check 压力
    //   .toolbarBackground(.bar) + .toolbarRole(.editor) 触发 SwiftUI 推断递归, 拆开避免 60s 超时
    //   (memory V6.28 ContentView type-check timeout 同源教训 — 拆 modifier 链)
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem {
            Button { toolbarActions.onExport() } label: {
                Label("导出", systemImage: "square.and.arrow.up")
            }
            .toolbarSymbolButton()
            .help("导出")
            .accessibilityLabel("导出")
        }
        ToolbarItem {
            Button { toolbarActions.onDelete() } label: {
                Label("删除", systemImage: "trash")
            }
            .toolbarSymbolButton()
            .disabled(selectionEmpty)
            .help("删除")
            .accessibilityLabel("删除")
        }
        ToolbarItem {
            Button { toolbarActions.onQuickLook() } label: {
                Label("预览", systemImage: "eye")
            }
            .toolbarSymbolButton()
            .disabled(selectionEmpty || !selectionSingle)
            .help("快速查看 (空格)")
            .accessibilityLabel("预览")
        }
        ToolbarItem {
            Button { showingFilter.toggle() } label: {
                Label("筛选", systemImage: "line.3.horizontal.decrease.circle")
            }
            .toolbarSymbolButton()
            .help("筛选")
            .accessibilityLabel("筛选")
            .overlay(alignment: .topTrailing) {
                if filterState.isActive {
                    Text("\(filterState.activeCount)")
                        .font(Typography.badge).foregroundStyle(.white)
                        .padding(Spacing.xs).background(Color.red).clipShape(Circle())
                        .offset(x: 8, y: -8)
                }
            }
            .popover(isPresented: $showingFilter) {
                FilterPanelView(filterState: $filterState, folders: allFolders, tags: allTags, onClose: { showingFilter = false })
            }
        }
        ToolbarItem {
            Button { showingSortPopover.toggle() } label: {
                Label("排序", systemImage: sortOption.toolbarIcon)
            }
            .toolbarSymbolButton()
            .help("排序")
            .accessibilityLabel("排序")
            .popover(isPresented: $showingSortPopover) {
                VStack(alignment: .leading, spacing: 0) {
                    sortFieldRow(icon: "calendar", name: "导入时间",
                                  isActive: sortOption == .importedAtDesc || sortOption == .importedAtAsc,
                                  direction: sortOption == .importedAtDesc ? "↓ 最新" : sortOption == .importedAtAsc ? "↑ 最早" : nil)
                        .onTapGesture {
                            if sortOption == .importedAtDesc { sortOption = .importedAtAsc }
                            else { sortOption = .importedAtDesc }
                            showingSortPopover = false
                        }
                    sortFieldRow(icon: "doc", name: "文件名",
                                  isActive: sortOption == .filenameDesc || sortOption == .filenameAsc,
                                  direction: sortOption == .filenameDesc ? "↓ Z→A" : sortOption == .filenameAsc ? "↑ A→Z" : nil)
                        .onTapGesture {
                            if sortOption == .filenameDesc { sortOption = .filenameAsc }
                            else { sortOption = .filenameDesc }
                            showingSortPopover = false
                        }
                    sortFieldRow(icon: "externaldrive.fill", name: "文件大小",
                                  isActive: sortOption == .fileSizeDesc || sortOption == .fileSizeAsc,
                                  direction: sortOption == .fileSizeDesc ? "↓ 最大" : sortOption == .fileSizeAsc ? "↑ 最小" : nil)
                        .onTapGesture {
                            if sortOption == .fileSizeDesc { sortOption = .fileSizeAsc }
                            else { sortOption = .fileSizeDesc }
                            showingSortPopover = false
                        }
                    Divider().padding(.vertical, 2)
                    sortFieldRow(icon: "arrow.up.arrow.down", name: "自定义排序",
                                  isActive: sortOption == .customOrder, direction: nil)
                        .onTapGesture { sortOption = .customOrder; showingSortPopover = false }
                }
                .padding(Spacing.xsPlus).frame(width: LayoutMetrics.popoverMedium)
                .accessibilityLabel("排序选项")
            }
        }
        ToolbarItem {
            Button { showingViewPopover.toggle() } label: {
                Label("视图", systemImage: viewMode.icon)
            }
            .toolbarSymbolButton()
            .help("视图模式")
            .accessibilityLabel("视图")
            .popover(isPresented: $showingViewPopover) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(ViewMode.allCases) { mode in
                        Button { viewMode = mode; showingViewPopover = false } label: {
                            Label(mode.label, systemImage: mode.icon).font(Typography.body)
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        // V6.95.4 (visual V-2.6): popover row padding 走 PopoverMetrics
                        //   12pt 跟 Spacing.md 等值, 但语义是"popover row", token 化更明确
                        .padding(.horizontal, PopoverMetrics.padding).padding(.vertical, 5)
                        .background(mode == viewMode ? Surface.selected(for: colorScheme) : Color.clear)
                        .cornerRadius(4)
                    }
                }
                .padding(Spacing.xsPlus).frame(width: LayoutMetrics.popoverNarrow)
                .accessibilityLabel("视图模式")
            }
        }
        // V6.79: toolbar 缩略图大小控件 — 1 个 Slider 替代 +- 两个 button
        //   绑 settings.thumbnailSize (持久化), 100...250 step 10 (跟 Settings 一致)
        //   SettingsView slider 已删 (V6.79.2), toolbar 唯一入口
        //   Photos 真版 view options 模式: toolbar 内嵌 slider (SwiftUI Slider 在 macOS 是 NSSlider)
        ToolbarItem {
            HStack(spacing: Spacing.xsPlus) {
                Slider(value: $thumbnailSize, in: 100...250, step: 10)
                    .frame(width: 120)
                    .accessibilityLabel("缩略图大小")
                    .accessibilityValue("\(Int(thumbnailSize)) px")
                // V6.95.4 (visual V-2.5): toolbar 数值 11pt → 12pt (captionPlus + 等宽数字)
                //   Photos 真版 view options toolbar 数值 12pt, 11pt 在 toolbar 偏小
                //   .monospacedDigit() 保留 — slider 拖动时数字宽度不抖动
                Text("\(Int(thumbnailSize))")
                    .font(Typography.captionPlus.monospacedDigit())
                    .foregroundStyle(Surface.textSecondary)
                    .frame(width: 32, alignment: .trailing)
            }
        }
        ToolbarItem {
            Button { toolbarActions.onImport() } label: {
                if importProgress > 0 {
                    HStack(spacing: Spacing.xs) {
                        ProgressView(value: importProgress).progressViewStyle(.linear).frame(width: 36)
                        // V6.95.4 (visual V-2.5): 导入进度 11pt → 12pt (captionPlus)
                        //   11pt 偏小, 12pt 是 macOS 真版 toolbar 进度文字尺寸
                        Text("\(Int(importProgress * 100))%").font(Typography.captionPlus.monospacedDigit())
                    }
                } else {
                    Label("导入", systemImage: "square.and.arrow.down")
                }
            }
            .toolbarSymbolButton()
            .help(importProgress > 0 ? "导入中..." : "导入 (⌘O)").accessibilityLabel("导入")
        }
        // V6.95.1 (Part 6): 删 .primaryAction ⓘ 注释 — 详情面板已从主窗口整体移除
        //   单图详情列由 ImmersivePhotoView 内置 (i 键 toggle 320pt 右列)
        //   主窗口 toolbar 维持 8 项 (导出/删除/预览/筛选/排序/视图/slider/导入)
    }

    var body: some View {
        // V6.95.1 (Part 6): 删 detail 列 (主窗口只留 sidebar │ content)
        //   NavigationSplitView 两栏模式 — sidebar 折叠/列宽仍走原生 API
        //   单图详情已迁 ImmersivePhotoView 内 HStack 右列 (320pt, i 键 toggle)
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 160, ideal: 220, max: 320)
        } detail: {
            center
        }
        // V6.93: 删 L243-247 重复的导出 ToolbarItem — toolbarContent 已包含导出 button (L111-113)
        //   V6.83 revert toolbar 分组时遗留的兜底代码, 一直未清, 导致 toolbar 有 2 个相同导出 button
        //   toolbarContent 是私有 @ToolbarContentBuilder 包含 9 个 ToolbarItem (导出/删除/预览/筛选/排序/视图/slider/导入/回退 export 兜底)
        //   删重复后 .toolbar { toolbarContent } 单一来源, 跟 segmented Picker(.segmented) 单一来源模式一致
        .toolbar { toolbarContent
            }.searchable(text: $searchText, placement: .toolbar, prompt: Copy.searchPlaceholder) {
            // V6.74.4: 搜索自动建议 — 显示最近 20 个搜索词 (Photos / Finder 范式)
            //   点 suggestion → searchCompletion 自动填入 searchText → 走 binding setter
            ForEach(recentSearches, id: \.self) { recent in
                Text(recent)
                    .searchCompletion(recent)
            }
            // V6.74.4: 清空最近搜索 — suggestion 末尾 button (History 概念)
            if !recentSearches.isEmpty {
                Divider()
                Button(Copy.clearRecentSearches) {
                    recentSearches = []
                }
            }
        }
        .onSubmit(of: .search) { onSearchSubmit(searchText) }
        .scrollDisabled(isBoxSelecting)
        // V6.85: 取消 toolbar 磨砂玻璃效果
        //   V6.84 加的 .toolbarBackground(.bar, for: .windowToolbar) 用户实测仍觉得磨砂感过重
        //   改成走系统默认 toolbar 样式 (无额外 background) — 跟 V6.80 之前 V6.62 一样
        //   保留 .toolbarRole(.editor) — editor role 影响 item 视觉锤/间距, 跟磨砂玻璃独立
        //   macOS 系统默认 toolbar 已有微妙 separator/divider, 不需要 SwiftUI 手动铺材质
        .toolbarRole(.editor)  // macOS 14+ — editor toolbar role (Photos 真版)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: onDrop)
        .overlay {
            if isDropTargeted {
                dropOverlay
                    .transition(.opacity)
            }
        }
    }

    // V6.80: 暂不引入 toolbarBackground API — SDK 签名未实测验证, 后续 V6.81+ 实施
    private func sortFieldRow(icon: String, name: String, isActive: Bool, direction: String?) -> some View {
        HStack {
            Label(name, systemImage: icon).font(Typography.body).foregroundStyle(isActive ? .primary : .secondary)
            Spacer()
            if let dir = direction {
                Text(dir).font(Typography.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(isActive ? Surface.selected(for: colorScheme) : Color.clear)
        .cornerRadius(4)
        .contentShape(Rectangle())
    }

    // MARK: - Drop Overlay

    private var dropOverlay: some View {
        ZStack {
            Rectangle()
                .fill(Material.dropOverlay)
                .opacity(0.95)
            RoundedRectangle(cornerRadius: Radius.floating)
                .strokeBorder(
                    Color.accentColor,
                    style: StrokeStyle(lineWidth: 4, dash: [8, 4])
                )
                .padding(Spacing.sm)
            VStack(spacing: Spacing.md) {
                Image(systemName: "square.and.arrow.down.fill")
                    .font(Typography.emptyStateIconLarge)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
                Text(Copy.dropReleaseToImport)
                    .font(Typography.title.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(Copy.dropSupportedTypes)
                    .font(Typography.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .allowsHitTesting(false)
    }
}
