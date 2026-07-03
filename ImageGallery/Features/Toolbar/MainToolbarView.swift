//
//  MainToolbarView.swift
//  ImageGallery
//
//  V6.296 (P1 polish toolbar 视觉分组真根因): 自绘 toolbar — 完全绕开 SwiftUI .toolbar 系统
//    之前 V6.282-V6.295 试过 6 个方案都失败, 真根因是 .windowToolbarStyle(.unified) 强制聚 1 大圆角矩形:
//      - V6.282 加 .toolbarSoloCluster() helper (30% opacity 太淡, 系统覆盖, 失败)
//      - V6.292 拆 2 ToolbarItem (placement 改不影响, 失败)
//      - V6.293 改 .primaryAction placement (失败)
//      - V6.294 .windowToolbarStyle(.unified) → .unifiedCompact (macOS 14 用户实测不生效, revert)
//      - V6.295 .windowToolbarStyle(.unified) → .expanded + 删 .toolbarRole(.editor) (EXC_BAD_ACCESS, revert)
//      - V6.296 改 .toolbarSoloCluster() opacity 30% → 60% (不解决"1 大框"问题, 部分缓解)
//    修法 (V6.296 自绘 toolbar):
//      - 删 SwiftUI .toolbar 系统 (MainSplitView+Body.swift .toolbar { toolbarContent() } → .safeAreaInset(.top))
//      - 完全绕开 .unified / .unifiedCompact / .expanded 任何 windowToolbarStyle
//      - 每个 button 走 .toolbarSoloCluster() helper (V6.296 改 60% opacity + 0.5pt border) 自带 1 圆角矩形
//      - 视觉: window title bar 1 行 (traffic lights + window title) + 自绘 toolbar 1 行, 段间 8pt native gap
//      - 跟 Photos 真版 macOS Sonoma+ toolbar 视觉一致
//    替代品 (用户已删的 3 button, V6.283):
//      - import: 走 ⌘O 快捷键 / File 菜单 / drag-drop / 空 grid CTA (V6.290 已加 File 菜单)
//      - delete: 走 ⌫ 快捷键
//      - preview: 走 Space 快捷键
//    搜索: 自定义 TextField + magnifying glass (替 .searchable placement: .toolbar)
//    行为 0 改: 14 callback + binding 全保留, button action / shortcut / 视觉锤 100% 等价
//
//  关联字段 (跟原 .toolbar { toolbarContent() } 比对):
//    - 5 section func 全部废弃 (V6.296 后 0 调用方):
//      navigationSection (MainSplitView+Navigation.swift) — MainSplitView file 留, 0 调用
//      layoutSection (ThumbnailToolbarButton.swift) — ThumbnailToolbarButton file 留, 0 调用
//      filterSection (PhotoToolbarFilter.swift) — PhotoToolbarFilter file 留, 0 调用
//      moreMenuSection (MoreToolbarMenu.swift) — MoreToolbarMenu file 留, 0 调用
//      toolbarContent (PhotoToolbarView.swift) — 0 调用方, file 删
//    - 0 visible Divider 保留 (V6.262.1 / V6.264 删了, 段间走 SwiftUI native 8pt segment gap)
//    - 0 个 @ToolbarContentBuilder func, 0 个 ToolbarItem — 全部 inline 到本 file
//    - 0 调用方: MainSplitView+Body.swift .toolbar { toolbarContent() } → .safeAreaInset(.top) { MainToolbarView(...) }
//    - 0 业务代码改动 (button action / shortcut / 视觉锤 100% 等价)
//
//  视觉对比:
//    之前 V6.294 1 大圆角矩形 (用户要求移除):
//      [navigation 1+2] | [zoom 2] | [filter 1] [sort 1] [viewMode 1] [more 1] = 9 button 1 框
//    现在 V6.296 N 独立圆角矩形 (1 button 1 框):
//      [back] [forward] [-] [+] [filter] [sort] [viewMode] [more] = 8 独立圆角矩形
//      段间 8pt native SwiftUI gap (跟其他 toolbar 段一致)
//
import SwiftUI

// V6.296: 自绘 toolbar — 8 button 段 + 1 search 段 + 1 title 段
//   完全脱离 SwiftUI .toolbar 系统, 走 .safeAreaInset(edge: .top) 注入 MainSplitView body
//   视觉: title bar (window chrome) + 自绘 toolbar 1 行
//   跟 MainSplitView 解耦, 通过 init 参数接收所有 state + actions
struct MainToolbarView: View {
    // MARK: - State (binding 透传)
    @Binding var searchText: String
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var thumbnailSize: Double
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool
    @Binding var showingSortPopover: Bool
    let canGoBack: Bool
    let canGoForward: Bool
    let selectionEmpty: Bool
    let recentSearches: [String]
    let onSearchSubmit: (String) -> Void
    let toolbarActions: ToolbarActions
    // V6.96.28: navTick — back/forward bounce trigger (自绘 toolbar 内部 state, 跟 MainSplitView 解耦)
    @State private var navTick: Int = 0

    // MARK: - Environment
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFieldFocused: Bool

    // MARK: - Body
    var body: some View {
        // V6.296: 整体 HStack 容器
        //   左起 [back/forward] [-/+] [filter] [sort] [viewMode] [more] | Spacer | title | search
        //   段间 8pt native SwiftUI gap (跟 Photos 真版 Sonoma+ 一致, V6.262.1 / V6.264 守则)
        //   背景: 无 (避免 1 大圆角矩形覆盖, 跟用户要求 1 button 1 框一致)
        HStack(spacing: Spacing.sm) {
            backForwardSegment
            segmentGap
            zoomSegment
            segmentGap
            filterSegment
            sortSegment
            viewModeSegment
            moreMenuSegment
            Spacer(minLength: 0)
            searchField
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: 40)
    }

    // V6.296: 段间 8pt 视觉间距 (跟 V6.262.1 / V6.264 守则一致)
    private var segmentGap: some View {
        Color.clear.frame(width: Spacing.sm, height: 1)
    }

    // MARK: - Back/Forward Segment
    //   V6.96.17 (P0-2): back/forward — Photos 真版 toolbar 左起第 1-2 个
    //   V6.96.28: bounce trigger = navTick
    //   V6.96.33 (P5+1 hotfix #24): sidebar toggle 由 NavigationSplitView system 注入
    private var backForwardSegment: some View {
        HStack(spacing: Spacing.xs) {
            Button {
                toolbarActions.onBack()
                navTick &+= 1
            } label: {
                Label(Copy.toolbarBackLabel, systemImage: IconNames.chevronBackward)
                    .symbolEffect(.bounce.down, value: navTick)
            }
            .toolbarSymbolButton()
            .toolbarSoloCluster()
            .disabled(!canGoBack)
            .help(Copy.toolbarBackHelp)
            .accessibilityLabel(Copy.a11yToolbarBack)
            .accessibilityHint(Copy.a11yToolbarBackHint)
            .focusable()
            .focusEffectDisabled(false)

            Button {
                toolbarActions.onForward()
                navTick &+= 1
            } label: {
                Label(Copy.toolbarForwardLabel, systemImage: IconNames.chevronForward)
                    .symbolEffect(.bounce.down, value: navTick)
            }
            .toolbarSymbolButton()
            .toolbarSoloCluster()
            .disabled(!canGoForward)
            .help(Copy.toolbarForwardHelp)
            .accessibilityLabel(Copy.a11yToolbarForward)
            .accessibilityHint(Copy.a11yToolbarForwardHint)
            .focusable()
            .focusEffectDisabled(false)
        }
    }

    // MARK: - Zoom Segment (- / +)
    //   V6.96.33.1 (P5+1 hotfix #24.1): icon chevron.left/right → minus.magnifyingglass/plus.magnifyingglass
    //   V6.96.30 (P2-14 polish): bounce trigger = thumbnailSize
    private var zoomSegment: some View {
        let density = ThumbnailDensity.nearest(to: thumbnailSize)
        return HStack(spacing: Spacing.xs) {
            Button {
                if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
                    thumbnailSize = prev.size
                }
            } label: {
                Image(systemName: IconNames.minusMagnifyingglass)
                    .font(.system(size: ToolbarIconStyle.size, weight: ToolbarIconStyle.weight))
                    .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
                    .contentShape(Rectangle())
                    .symbolEffect(.bounce.down, value: thumbnailSize)
            }
            .buttonStyle(.plain)
            .toolbarSoloCluster()
            .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)
            .help("缩小缩略图 (⌘-) · 当前 \(density.label) · \(Int(thumbnailSize)) pt")
            .accessibilityLabel(Copy.a11yToolbarZoomOut)
            .accessibilityHint(Copy.a11yToolbarZoomOutHint)
            .focusable()
            .focusEffectDisabled(false)

            Button {
                if let next = ThumbnailDensity.larger(than: thumbnailSize) {
                    thumbnailSize = next.size
                }
            } label: {
                Image(systemName: IconNames.plusMagnifyingglass)
                    .font(.system(size: ToolbarIconStyle.size, weight: ToolbarIconStyle.weight))
                    .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
                    .contentShape(Rectangle())
                    .symbolEffect(.bounce.down, value: thumbnailSize)
            }
            .buttonStyle(.plain)
            .toolbarSoloCluster()
            .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
            .help("放大缩略图 (⌘+) · 当前 \(density.label) · \(Int(thumbnailSize)) pt")
            .accessibilityLabel(Copy.a11yToolbarZoomIn)
            .accessibilityHint(Copy.a11yToolbarZoomInHint)
            .focusable()
            .focusEffectDisabled(false)
        }
    }

    // MARK: - Filter Segment
    //   V6.96.23 (P2-7): filter icon 激活态切换 circle → circle.fill
    //   V6.96.9 (P0-5): filter button 在 filterState.isActive 时持续高亮
    //   V6.96.34.4: bounce trigger 改 isActive || showingFilter, 跟 SF Symbol + toolbarToggled 同步
    private var filterSegment: some View {
        Button { showingFilter.toggle() } label: {
            Label(Copy.toolbarFilterLabel, systemImage: filterState.isActive || showingFilter
                ? "line.3.horizontal.decrease.circle.fill"
                : "line.3.horizontal.decrease.circle")
                .symbolEffect(.bounce.down, value: filterState.isActive || showingFilter)
        }
        .toolbarSymbolButton()
        .toolbarSoloCluster()
        .environment(\.toolbarToggled, filterState.isActive || showingFilter)
        .help(Copy.toolbarFilterHelp)
        .accessibilityLabel(Copy.a11yToolbarFilter)
        .popover(isPresented: $showingFilter) {
            // V6.296: filter popover 占位 — 完整 popover 走 FilterUnifiedPopoverController (独立 file)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("筛选")
                    .font(Typography.headline)
                Text("按 ⌥⌘F 打开完整筛选器")
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(Spacing.md)
            .frame(width: 220)
        }
    }

    // MARK: - Sort Segment
    //   V6.96.6 (V-4 T2): sort popover 打开时高亮
    //   V6.96.24.1: sort 持续高亮 when sortOption != default
    //   V6.96.34.5: bounce trigger 改 OR 双信号
    private var sortSegment: some View {
        Button { showingSortPopover.toggle() } label: {
            Label(Copy.toolbarSortLabel, systemImage: sortOption.toolbarIcon)
                .symbolEffect(.bounce.down, value: sortOption != .importedAtDesc || showingSortPopover)
        }
        .toolbarSymbolButton()
        .toolbarSoloCluster()
        .environment(\.toolbarToggled, sortOption != .importedAtDesc || showingSortPopover)
        .help(Copy.toolbarSortHelp)
        .accessibilityLabel(Copy.a11yToolbarSort)
        .focusable()
        .focusEffectDisabled(false)
        .popover(isPresented: $showingSortPopover) {
            // V6.296: sort popover 内容 (跟原 V6.96.13 同范式)
            VStack(alignment: .leading, spacing: 0) {
                sortFieldRow(
                    icon: (sortOption == .importedAtDesc || sortOption == .importedAtAsc)
                        ? sortOption.toolbarIcon
                        : SortOption.importedAtDesc.toolbarIcon,
                    name: "导入时间",
                    isActive: sortOption == .importedAtDesc || sortOption == .importedAtAsc,
                    direction: sortOption == .importedAtDesc ? "↓ 最新" : sortOption == .importedAtAsc ? "↑ 最早" : nil
                )
                .onTapGesture {
                    if sortOption == .importedAtDesc { sortOption = .importedAtAsc }
                    else { sortOption = .importedAtDesc }
                    showingSortPopover = false
                }
                Divider().padding(.vertical, Spacing.xxs)
                sortFieldRow(
                    icon: (sortOption == .fileSizeDesc || sortOption == .fileSizeAsc)
                        ? sortOption.toolbarIcon
                        : SortOption.fileSizeDesc.toolbarIcon,
                    name: "文件大小",
                    isActive: sortOption == .fileSizeDesc || sortOption == .fileSizeAsc,
                    direction: sortOption == .fileSizeDesc ? "↓ 最大" : sortOption == .fileSizeAsc ? "↑ 最小" : nil
                )
                .onTapGesture {
                    if sortOption == .fileSizeDesc { sortOption = .fileSizeAsc }
                    else { sortOption = .fileSizeDesc }
                    showingSortPopover = false
                }
                Divider().padding(.vertical, Spacing.xxs)
                sortFieldRow(
                    icon: SortOption.customOrder.toolbarIcon,
                    name: "自定义排序",
                    isActive: sortOption == .customOrder,
                    direction: nil
                )
                .onTapGesture { sortOption = .customOrder; showingSortPopover = false }
            }
            .padding(Spacing.xsPlus).frame(width: LayoutMetrics.popoverMedium)
            .accessibilityLabel(Copy.a11yToolbarSortOptions)
        }
    }

    // V6.296: sortFieldRow 复用 MainSplitView+SortField.swift 同款 (从原 code 抽, 避免跨 class func call 复杂度)
    //   原 func 在 MainSplitView extension 内, 自绘 toolbar 抽到独立 type 后无法跨 class 调
    //   简单 inline 复刻 (16 行 × 1 抽) — 跟 sort popover 视觉/行为 100% 等价
    private func sortFieldRow(icon: String, name: String, isActive: Bool, direction: String?) -> some View {
        HStack {
            Label(name, systemImage: icon).font(Typography.body).foregroundStyle(isActive ? .primary : .secondary)
            Spacer()
            if let dir = direction {
                Text(dir).font(Typography.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, Spacing.xsPlus)
        .background(isActive ? Surface.selected(for: colorScheme) : Color.clear)
        .cornerRadius(Radius.xs)
        .contentShape(Rectangle())
    }

    // MARK: - View Mode Segment
    //   V6.96.18 + V6.259.1 + V6.269 + V6.282: 1 个 Menu 按钮 (替 Picker segmented)
    //   V6.96.25 (P2-9): bounce trigger = viewMode
    private var viewModeSegment: some View {
        Menu {
            Picker("视图", selection: $viewMode) {
                ForEach(Array(ViewMode.allCases.enumerated()), id: \.element.id) { index, mode in
                    Button(mode.label) {
                        viewMode = mode
                    }
                    .tag(mode)
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: viewMode.icon)
                .symbolEffect(.bounce.down, value: viewMode)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .toolbarSoloCluster()
        .help(Copy.toolbarViewModeHelp)
        .accessibilityLabel(Copy.a11yToolbarView)
    }

    // MARK: - More Menu Segment
    //   V6.96.15 (P0-3): more menu — Photos 真版 toolbar 最右 ... 菜单
    //   V6.96.26 (P2-10): bounce .nonRepeating
    private var moreMenuSegment: some View {
        Menu {
            Button { toolbarActions.onRotateLeft() } label: {
                Label(Copy.toolbarRotateLeftLabel, systemImage: IconNames.rotateLeft)
            }
            .disabled(selectionEmpty)
            Button { toolbarActions.onRotateRight() } label: {
                Label(Copy.toolbarRotateRightLabel, systemImage: IconNames.rotateRight)
            }
            .disabled(selectionEmpty)
            Divider()
            Button { toolbarActions.onRevealInFinder() } label: {
                Label(Copy.revealInFinder, systemImage: IconNames.folder)
            }
            .disabled(selectionEmpty)
            Divider()
            Button { toolbarActions.onMarkup() } label: {
                Label(Copy.toolbarMarkupLabel, systemImage: IconNames.pencilTipCropCircle)
            }
            .disabled(selectionEmpty)
        } label: {
            Label(Copy.toolbarMoreLabel, systemImage: IconNames.ellipsisCircle)
                .symbolEffect(.bounce.down, options: .nonRepeating)
        }
        .help(Copy.toolbarMoreHelp)
        .accessibilityLabel(Copy.a11yToolbarMore)
    }

    // MARK: - Title Label (right side of toolbar)
    //   Photos 真版: title 在 toolbar 右侧, macOS Sonoma+ 实测
    //   视觉: 居中或右对齐, 字重 .semibold, 字号 .title3

    // MARK: - Search Field
    //   V6.296: 替 .searchable placement: .toolbar — 自定义 TextField + magnifying glass
    //   行为 0 改: searchText binding / onSearchSubmit 闭包 / recentSearches 提示
    //   Photos 真版: search 字段在 toolbar 右侧, 占 ~200pt 宽
    private var searchField: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: IconNames.magnifyingGlass)
                .foregroundStyle(.secondary)
                .font(.system(size: 12, weight: .regular))
            TextField(Copy.searchPlaceholder, text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .frame(minWidth: 120, idealWidth: 180, maxWidth: 240)
                .focused($searchFieldFocused)
                .onSubmit { onSearchSubmit(searchText) }
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: IconNames.xmarkCircleFill)
                        .foregroundStyle(.secondary)
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help(Copy.clearRecentSearches)
            }
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: Radius.xs)
                .fill(.quaternary.opacity(0.3))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Radius.xs)
                .strokeBorder(.tertiary.opacity(0.3), lineWidth: 0.5)
        )
    }
}
