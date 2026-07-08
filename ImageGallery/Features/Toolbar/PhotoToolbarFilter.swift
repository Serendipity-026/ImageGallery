//
//  PhotoToolbarFilter.swift
//  ImageGallery
//
//  V6.143 (UI refactor 6/?): MainSplitView toolbar 拆 4 file 之二
//  原位置 MainSplitView.swift L402-565 (164 行)
//  1 @ToolbarContentBuilder func: filterSection
//  V6.95.16.14: 筛选/排序/视图 — 4 ToolbarItemGroup
//  跟 V6.128 / V6.141 / V6.142 范式一致 (抽 extension 到独立 file, 全 file 迁移 0 业务代码改动)
//
//  V6.96.34 (P0 toolbar style system): 删 2 冗余 .font (filter / sort button)
//   之前: 2 个 button 写 .font(.system(size: LayoutMetrics.toolbarIcon)) 是 dead code (ToolbarButtonStyle 覆盖)
//   改: 删冗余, 走 ToolbarButtonStyle 内部统一常量
//   0 业务逻辑改动
//
//  V6.96.34.4 (P0-4 polish): filter button bounce trigger 跟 toolbarToggled 同步
//   bug: filter button 3 个属性用了 2 套 trigger 路径 (错位)
//     - SF Symbol 切换 (line 32): isActive || showingFilter  (2 档: 激活/开 popover 都切 fill)
//     - .environment(\\.toolbarToggled, ...) (line 50): isActive || showingFilter  (同上)
//     - .symbolEffect(.bounce.down, value: ...) (line 36): filterState.isActive  (1 档: 只激活 bounce)
//   现象: 用户只开 popover (不点 filter 选项) -> SF Symbol 切 fill + tint 切 highlighted + 0 bounce
//     视觉锤不完整, bounce 缺一档
//   修: bounce trigger 改 isActive || showingFilter, 跟 SF Symbol + toolbarToggled 完全同步
//     3 个属性同 trigger, 3 档 (idle / popover-only / active) 视觉行为统一
//   跟 V6.96.24.1 sort 持续高亮 + V6.96.34.5 (P2-1 follow-up) sort bounce 同步同 pattern
//   0 业务逻辑改动, 0 行为变化 (只是 bounce 触发时机更频繁 — 视觉锤补完)
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func filterSection() -> some ToolbarContent {
        // V6.282: filter 段 .primaryAction → .automatic + .toolbarSoloCluster()
        // V6.266: filter 段 .primaryAction — SwiftUI 自动加圆角矩形 grouped background
        // V6.282: filter 段 .primaryAction → .automatic + .toolbarSoloCluster()
        ToolbarItem(id: "imageGallery.filter", placement: .automatic) {
            Button { showingFilter.toggle() } label: {
                // V6.96.23 (P2-7 polish): filter icon 激活态切换 circle → circle.fill
                //   之前: filterState.isActive 用 .environment(.toolbarToggled) 高亮 background tint
                //     但 SF Symbol 本身一直是 .circle (空心) — 视觉锤不完整
                //     tint 高亮 + 空心 icon 视觉冲突, 跟 Photos 真版 filter 范式不符
                //   Photos 真版 (macOS Sonoma+): filter active 时 SF Symbol 切 .fill
                //     - line.3.horizontal.decrease.circle (idle) — 空心
                //     - line.3.horizontal.decrease.circle.fill (active) — 实心
                //     + 仍保留 badge 计数 (filterState.activeCount)
                //   改: 动态 SF Symbol 切换, .environment(.toolbarToggled) 跟 SF Symbol 同步
                //     idle + popover 关闭: 空心 circle
                //     active / popover 打开: 实心 circle.fill + 已有 badge
                //   性能: SF Symbol 切换是 0 开销 (SwiftUI Image system name 重渲染)
                // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                Label(Copy.toolbarFilterLabel, systemImage: filterState.isActive || showingFilter
                    ? IconNames.line3HorizontalDecreaseCircleFill
                    : IconNames.line3HorizontalDecreaseCircle)
                    // V6.96.23: SF Symbol 切换加 .symbolEffect(.bounce) — 视觉锤强化
                    //   filterState.isActive 变化触发 bounce, 用户感知"filter 已生效"
                    //   Photos 真版 (Sonoma+) filter 切换有 subtle bounce 反馈
                    // V6.96.34.4: bounce trigger 改 isActive || showingFilter, 跟 SF Symbol + toolbarToggled 同步
                    //   之前用 filterState.isActive — 跟 SF Symbol (line.3.horizontal.decrease.circle.fill) 切 fill 时机错位
                    //   用户只开 popover (不点 filter) -> SF Symbol 切 fill + tint 切 highlighted + 0 bounce (缺一档)
                    //   修: 同 SF Symbol 的 OR 双信号 trigger, 3 档视觉行为统一 (idle / popover / active)
                    .symbolEffect(.bounce.down, value: filterState.isActive || showingFilter)
            }
            .toolbarSymbolButton()
            .toolbarSoloCluster()
            // V6.96.9 (P0-5): filter button 在 filterState.isActive 时持续高亮 — Photos 真版 filter 视觉锤
            //   之前: 只在 popover 打开时高亮 (没显式 .environment 注入,所以默认不高亮)
            //   Photos 真版: filter 激活时 button 持续 tint (跟 .toggled 视觉一致)
            //   改: filterState.isActive 时 button tint,关闭 popover 后仍有视觉反馈
            //   badge (filterState.activeCount) 保持 V6.95.33 行为 — 红点 + 数字
            .environment(\.toolbarToggled, filterState.isActive || showingFilter)
            .help(filterState.isActive ? "筛选 · \(filterState.activeCount) 项已激活" : "筛选")
            .accessibilityLabel(Copy.a11yToolbarFilter)
            // V6.261.3 (P2 #15 toolbar focus order): filter button 加 .focusable() + focusEffectDisabled(false)
            //   之前: filter / sort button 0 focusable — Tab 键跳过, 键盘用户没法 navigate 到 filter 段
            //   Photos 真版 (macOS Sonoma+): 所有 toolbar button 接收 Tab focus, focus ring 视觉锤
            //   改: filter / sort button 加 .focusable() + .focusEffectDisabled(false) 跟 V6.95.53 nav/zoom 范式一致
            //   0 业务代码改动 (filterState 行为 0 改, popover 打开 0 改)
            .focusable()
            .focusEffectDisabled(false)
            .overlay(alignment: .topTrailing) {
                if filterState.isActive {
                    Text("\(filterState.activeCount)")
                        // V6.95.33 (polish P1-5 残部): 11pt badge → 12pt captionPlus
                        //   plan: "toolbar badge 11pt 偏小" — filter 激活计数快速浏览时 11pt 难读
                        //   Typography.badge = Font.caption2 (11pt), 改 Typography.captionPlus (12pt)
                        .font(Typography.captionPlus).foregroundStyle(.white)
                        .padding(Spacing.xs).background(Color.red).clipShape(Circle())
                        .offset(x: 8, y: -8)
                }
            }
            .popover(isPresented: $showingFilter) {
                // V6.409.1 (bug fix): V6.317 删 MainSplitView.allFolders/allTags dead field 后这行引用复活
        //   改成 MainSplitView 新加回的 folders/tags 字段 (caller ContentView 透传 ContentView @Query 进来)
        FilterPanelView(filterState: $filterState, folders: folders, tags: tags, onClose: { showingFilter = false })
            }
        }
        // V6.263 (P1 toolbar 视觉分组): sort button 段 — 之前 V6.95.16.14 是独立 ToolbarItemGroup
        //   改: 跟 filter button 同 ToolbarItemGroup (合并 filterSection 内的 2 段为 1 段)
        //     视觉: [filter] [sort] 4pt 紧贴 — 跟 (export+delete) 4pt cluster 范式一致
        //     0 业务代码改动
        // V6.266: sort 段独立 .primaryAction — SwiftUI 自动加圆角矩形 grouped background
        // V6.282: sort 段 .primaryAction → .automatic + .toolbarSoloCluster()
        ToolbarItem(id: "imageGallery.sort", placement: .automatic) {
            // V6.95.6 (V-4 T2): sort popover 打开时高亮 — Photos 真版 sort 选中态视觉锤
            //   .environment 必须在 .toolbarSymbolButton() 之前, 状态才能进 ButtonStyle
            // V6.95.6 (V-4 T2 修正): .environment 必须在 .toolbarSymbolButton() 之后
            //   .toolbarSymbolButton() 是 `extension Button` 上的方法, .environment 返回 some View
            //   SwiftUI modifier 链在 View tree 上组合, ButtonStyle 的 @Environment 仍能读
            //   跟 handoff 注释"必须在 Button 主体上注入"语义不同 — environment 是 tree propagation, 不是类型层面
            Button { showingSortPopover.toggle() } label: {
                // V6.96.24 (P2-8 polish): sort icon 加 .symbolEffect(.bounce) 反馈
                //   之前: sort button 走 .environment(.toolbarToggled, showingSortPopover) 高亮
                //     popover 打开/关闭时 button tint 切换, 但 SF Symbol 0 动画
                //   Photos 真版 (Sonoma+) sort 切换有 subtle bounce — 视觉锤强化
                //   跟 V6.96.23 filter icon bounce 保持同模式 (V-4 T2 一致性)
                //   value: showingSortPopover — popover 打开/关闭触发 bounce
                //   性能: symbolEffect 0 成本 (跟 filter 共享同一引擎)
                // V6.96.34.5 (P2-1 polish): bounce trigger 改 OR 双信号, 跟 .environment(\\.toolbarToggled, ...) 同步
                //   之前用 showingSortPopover (1 档) — 跟 V6.96.24.1 修过的 toolbarToggled 双信号路径错位
                //   bug: 用户在 popover 改了 sortOption -> 关 popover -> sort 持续高亮 (V6.96.24.1 OR 双信号) 但 0 bounce
                //   修: 改 sortOption != .importedAtDesc || showingSortPopover, 跟 toolbarToggled 完全同步
                //     sort 改了 sortOption OR 开/关 popover 都会 bounce, 跟 V6.96.34.4 filter 范式对齐
                // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                Label(Copy.toolbarSortLabel, systemImage: sortOption.toolbarIcon)
                    .symbolEffect(.bounce.down, value: sortOption != .importedAtDesc || showingSortPopover)
            }
            .toolbarSymbolButton()
            .toolbarSoloCluster()
            // V6.96.24.1 (P2-8 follow-up): sort 持续高亮 when sortOption != default
            //   之前 V6.96.24: 只 showingSortPopover 时高亮 (transient)
            //   跟 filter 比: filterState.isActive || showingFilter 走"持续+瞬时"双信号
            //   sort 只有"瞬时" 缺失"持续" — 用户切了 fileSize 后关闭 popover, button 立刻灰回去
            //   Photos 真版 (Sonoma+): sort 改后 button 持续高亮, 表达"已定制排序"
            //   修: sortOption != .importedAtDesc (默认) → 持续高亮, 跟 filter 范式对齐
            .environment(\.toolbarToggled, sortOption != .importedAtDesc || showingSortPopover)
            .help(Copy.toolbarSortHelp)
            .accessibilityLabel(Copy.a11yToolbarSort)
            // V6.261.3 (P2 #15 toolbar focus order): sort button 加 .focusable()
            //   跟 filter button 同范式 — 跟 V6.95.53 nav/zoom 范式一致
            .focusable()
            .focusEffectDisabled(false)
            .popover(isPresented: $showingSortPopover) {
                // V6.96.13 (bug fix): popover row icon 跟 toolbar button icon 不一致
                //   之前: popover 3 row 用硬编码 icon (calendar / ruler / arrow.up.arrow.down)
                //     - 导入时间: popover "calendar" vs toolbar clock.fill/clock ❌
                //     - 文件大小: popover "ruler" vs toolbar arrow.down.circle.fill/arrow.up.circle ❌
                //     - 自定义: popover IconNames.arrowUpArrowDown vs toolbar arrow.up.arrow.down ✅
                //   bug: 用户在 popover 选"文件大小 ↓ 最大", toolbar 显示 arrow.down.circle.fill
                //     popover 仍然显示 ruler — 视觉"换页"感, 跟 Photos 真版 icon 一致性范式不符
                //   修: 改用 sortOption.toolbarIcon (V6.96.8 已字段+方向双信号) — 跟 toolbar 100% 对齐
                //     - 导入时间行: 当前 sortOption 若是 importedAtDesc → clock.fill, importedAtAsc → clock
                //       若未选 (例如 fileSizeDesc 时), 用导入时间默认 desc 方向 clock.fill
                //     - 文件大小行: 当前 sortOption 若是 fileSizeDesc → arrow.down.circle.fill
                //       若未选, 用 fileSize 默认 desc 方向 arrow.down.circle.fill
                //     - 自定义排序行: 仍 arrow.up.arrow.down (无方向)
                // V6.459.9.11 (P0 sort popover 完整性修复): 加文件名行 + 改善激活态视觉
                //   之前 bug:
                //     1. popover 只有 3 行 (导入时间/文件大小/自定义), 漏文件名 (filenameAsc/Desc)
                //        → 当 SortOption 是 filenameAsc (真版 default) 时, 3 行全 inactive → 全灰色显示
                //        → 用户感知"popover 显示为灰色" (L31 sortFieldRow .secondary 文本)
                //     2. toolbar icon UI bug: toolbar button 显示 textformat.size.smaller (filenameAsc icon)
                //        在 customOrder/fileSizeDesc 等其他 sort 时仍显示文件名 icon, 视觉错位
                //   修:
                //     - 加文件名行, 完整覆盖 SortOption 7 case (3 字段 × 2 方向 + 1 自定义)
                //     - 默认 inactive 文本走 .primary 而非 .secondary (SortField 全灰问题)
                //       → inactive row 仍走 Surface.hover (轻量高亮), 文本 primary 让 row 可读不灰
                //     - 行 active 态走 Surface.selected + .primary 文本, 视觉锤跟 Photos 真版一致
                //   0 业务逻辑改动: sortOption 7 个 case 全部覆盖, onTapGesture 行为不变
                VStack(alignment: .leading, spacing: 0) {
                    sortFieldRow(
                        icon: (sortOption == .importedAtDesc || sortOption == .importedAtAsc)
                            ? sortOption.toolbarIcon
                            : SortOption.importedAtDesc.toolbarIcon,
                        name: Copy.sortCategoryImportTime,
                        isActive: sortOption == .importedAtDesc || sortOption == .importedAtAsc,
                        direction: sortOption == .importedAtDesc ? "↓ 最新" : sortOption == .importedAtAsc ? "↑ 最早" : nil
                    )
                    .onTapGesture {
                        if sortOption == .importedAtDesc { sortOption = .importedAtAsc }
                        else { sortOption = .importedAtDesc }
                        showingSortPopover = false
                    }
                    Divider().padding(.vertical, Spacing.xxs)
                    // V6.459.9.11 新增: 文件名行 — 之前 popover 漏, SortOption.filenameAsc/Desc 无 row 映射
                    sortFieldRow(
                        icon: (sortOption == .filenameAsc || sortOption == .filenameDesc)
                            ? sortOption.toolbarIcon
                            : SortOption.filenameAsc.toolbarIcon,
                        name: Copy.sortCategoryFilename,
                        isActive: sortOption == .filenameAsc || sortOption == .filenameDesc,
                        direction: sortOption == .filenameAsc ? "A → Z" : sortOption == .filenameDesc ? "Z → A" : nil
                    )
                    .onTapGesture {
                        if sortOption == .filenameAsc { sortOption = .filenameDesc }
                        else { sortOption = .filenameAsc }
                        showingSortPopover = false
                    }
                    Divider().padding(.vertical, Spacing.xxs)
                    sortFieldRow(
                        icon: (sortOption == .fileSizeDesc || sortOption == .fileSizeAsc)
                            ? sortOption.toolbarIcon
                            : SortOption.fileSizeDesc.toolbarIcon,
                        name: Copy.sortCategoryFileSize,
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
                        name: Copy.sortCategoryCustom,
                        isActive: sortOption == .customOrder,
                        direction: nil
                    )
                    .onTapGesture { sortOption = .customOrder; showingSortPopover = false }
                }
                .padding(Spacing.xsPlus).frame(width: LayoutMetrics.popoverMedium)
                .accessibilityLabel(Copy.a11yToolbarSortOptions)
            }
        }
        // V6.96.18 (P1-5 polish): view mode 改 Photos 真版 segmented Picker
        //   之前: button + popover (3 段 viewMode, 跟 sort 同样设计)
        //   Photos 真版: toolbar 中间是 segmented "年/月/所有照片" — 3 段直接显示在 toolbar
        //     用户一眼看到当前 viewMode, 点 segmented 段直接切
        //     不用 popover 嵌套 — 跟 macOS 原生 segmented control 风格一致
        //   改: Picker("视图", selection: $viewMode).pickerStyle(.segmented)
        //     - 3 段 button (网格/列表/时间线) 横向并排 — 选中态系统 tint
        //     - icon only 模式 (跟 toolbar 整体 icon 风格统一)
        //     - .labelsHidden() (Picker API 要求 label 但视觉隐藏)
        //   视觉对比: 之前 (单 button + popover 2 步) vs 现在 (segmented 1 步, 选中态永久可见)
        //   行为 0 改: viewMode binding 不变, 3 mode 切换 100% 等价
        // V6.96.25 (P2-9 polish): 切换 viewMode 时整 segmented Picker 加 .symbolEffect(.bounce)
        //   之前: 点 segmented 段, 选中态系统 tint 切换, 但 SF Symbol 0 动画
        //   Photos 真版 (macOS Sonoma+) segmented 段切换有 subtle bounce 反馈
        //     年/月/所有照片 切换时新选中段 icon 微弹一下
        //   改: Picker 内 ForEach 段 SF Symbol 加 .symbolEffect(.bounce.down, value: viewMode)
        //     viewMode 变化触发整 segmented 的 bounce, 视觉锤强化
        //   性能: 3 个 SF Symbol 共享同一 symbolEffect 引擎, 0 开销
        // V6.259.1 (P0 视图快捷键): ⌘1/⌘2/⌘3 视图模式切换 (Photos 真版范式)
        //   之前: segmented Picker 3 段只能点选, 无键盘快捷键 — 高频用户效率低
        //   Photos 真版 (macOS Sonoma+): 视图模式 ⌘1 网格 / ⌘2 列表 / ⌘3 时间线
        //   改: 3 段 button 加 .keyboardShortcut, 跟 menu + button 同步
        //   范式: SwiftUI Picker + ForEach 段 button + keyboardShortcut
        //   0 业务改动 (viewMode binding 不变, 切换行为 100% 等价)
        // V6.269 (P2 toolbar 视觉打磨): view mode 3 段 segmented Picker → 1 个 Menu 按钮 + 下拉
        //   之前 V6.96.18 + V6.259.1 + V6.266: Picker(.segmented) 3 段 button 占 1 toolbar 段 — 视觉宽度大
        //   Photos 真版 (macOS Sonoma+): view mode 是 1 个 button + menu (显示当前 mode icon, 点开下拉 3 选项)
        //   改: ToolbarItemGroup + Picker → ToolbarItem + Menu
        //     - Menu button label 用当前 viewMode.icon (切换时自动变, V6.96.18.1 bounce 保留)
        //     - Menu 内容 3 Picker 选项, 选中态系统 checkmark
        //     - ⌘1/⌘2/⌘3 快捷键移到 menu item (P0 视图快捷键范式保留, V6.259.1 行为不变)
        //   视觉: 1 个 button 占 1 段 (跟 export / delete / preview 段视觉一致) — 9 段变 9 段
        //     之前 9 段宽度: [nav 2] [export 1] [delete 1] [preview 1] [zoom 2] [filter 1] [sort 1] [viewMode 3] [more 1] [import 3] = 16 button 宽
        //     现在 9 段宽度: [nav 2] [export 1] [delete 1] [preview 1] [zoom 2] [filter 1] [sort 1] [viewMode 1] [more 1] [import 3] = 14 button 宽
        //     节省 2 button 宽 ≈ 50pt toolbar 横向空间
        //   行为 0 改: viewMode binding 不变, 切换 / 快捷键 / bounce 视觉锤 100% 等价
        // V6.282: view mode 段 .primaryAction → .automatic + .toolbarSoloCluster()
        ToolbarItem(id: "imageGallery.viewMode", placement: .automatic) {
            Menu {
                Picker("视图", selection: $viewMode) {
                    ForEach(Array(ViewMode.allCases.enumerated()), id: \.element.id) { index, mode in
                        Button(mode.label) {
                            viewMode = mode
                        }
                        .tag(mode)
                        // V6.259.1 (P0 视图快捷键): ⌘1/⌘2/⌘3 视图模式切换 (Photos 真版范式)
                        //   移从 Picker(.segmented) 段到 Menu item — 快捷键在 menu 内仍生效
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                // V6.96.18.1: bounce 移到 Menu button label 上 (V6.96.25 P2-9 polish 保留)
                //   切换 viewMode 触发整 Menu button bounce — 视觉锤强化
                Image(systemName: viewMode.icon)
                    .symbolEffect(.bounce.down, value: viewMode)
                    .toolbarMenuButton()
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .focusable()
            .focusEffectDisabled(false)
            .help(Copy.toolbarViewModeHelp)
            .accessibilityLabel(Copy.a11yToolbarView)
        }
    }
}
