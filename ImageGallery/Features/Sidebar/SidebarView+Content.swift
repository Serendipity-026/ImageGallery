//
//  SidebarView+Content.swift
//  ImageGallery
//
//  V6.133.2: 抽 sidebarContent (V3.5.8 Photos/Finder 混合风格 sidebar — 5 段: 我的图馆/智能文件夹/文件夹/标签/最近删除) 到独立 file
//    跟 V6.119-132 范式平行 — extension 跨 file 抽 @ViewBuilder private var 范式
//    0 业务改动, 1 computed var 抽走 (主 file 最大段, 151 行)
//    范式: header 加 extension SidebarView { var sidebarContent: some View { ... } }
//          抽段首行 private var sidebarContent → var sidebarContent, 末尾 } 既关 var 又关 ext
//
//  关联字段:
//    - @Binding var selection (主 file) — List(selection: $selection) 双向绑定
//    - folders / tags / smartFolders / recentSearches @Query (主 file) — List section 数据
//    - isMoreExpanded / isAlbumsExpanded / isSmartFoldersExpanded / isFoldersExpanded / isTagsExpanded
//      @AppStorage (主 file) — 5 段 DisclosureGroup 展开状态
//    - showingNewFolderAlert / showingNewTagAlert @State (主 file) — 新建 folder/tag alert
//    - newFolderName / newTagName @State (主 file) — TextField 输入
//    - dropTargetFolderID / isTrashDropTargeted @State (主 file) — drop target 视觉
//    - didBackfillSortOrder (主 file) — V6.95.10 first-launch 排序迁移
//    - libraryStats (主 file) — storage info 段 (V6.28 在 model.grid)
//    - createFolder() / createTag() (主 file private func) — alert button 调
//

import Foundation
import SwiftUI

extension SidebarView {
    var sidebarContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
            // V4.1.0 重构: 5 段清晰分层（Photos.app 风格）
            //   1. 我的图馆（含智能项 + 智能文件夹）
            //   2. 我的文件夹
            //   3. 标签
            //   4. 最近删除（单独 section，底部独立入口）
            //   5. 存储信息（在 List 外，固定在侧栏底部）

            // 2026-06-29 (B1-B6 改造 V6.95.50): 我的图馆 5 行 → 3 段扁平化
            //   取消"图库" DisclosureGroup, "全部" 不再单独显示 (用户从 selection 默认 .all 进入图库视图)
            //   5 行 (待整理/重复图/最近7天/大图) + 最近删除 → "更多项目" section
            //   智能文件夹 + 我的文件夹 → "相簿" section (Photos 真版命名)
            //   命名: "我的图馆" → "图库", "我的文件夹" → "相簿" (跟 Photos 真版一致)
            //   Photos 真版: 顶部无 "图库" 段, "全部" 默认 selection, 视觉更紧凑

            // ─── 更多项目 (全部/待整理/重复图/最近7天/大图/最近删除) ───
            // V6.455 (2026-07-06): 在更多项目段顶部新增 "全部" row
            //   之前 V6.95.50 B1-B6: 取消 sidebar 顶部 "图库" 段, "全部" 不显示 — 用户从 .all 默认 selection 进入
            //   改: "全部" 入口下沉到 "更多项目" 段顶部, 跟待整理/重复图/最近7天/大图/最近删除 平铺
            //   语义: "全部" = 图库所有照片 (排除 trash, 跟 libraryStats.inLibraryCount 一致)
            //   icon: IconNames.photoFill (跟 Photos 真版 "图库/Library" icon 一致)
            //   target: .all (跟 default selection 同源 — V6.08 SidebarSelection.all 已存在, 0 新增 type)
            //   视觉: 5 行 → 6 行 (顶部 + 1), 段总高 ≈ +28pt, 紧凑度可接受
            //   行为: 用户主动点 "全部" row 切回 selection=.all, 跟 default 行为一致
            //   a11y: VoiceOver 朗读 "全部, 3033 张照片" (跟其他 row 同 pattern)
            DisclosureGroup(isExpanded: $isMoreExpanded) {
                sidebarRow(icon: IconNames.photoFill, label: Copy.sidebarAll, count: libraryStats.inLibraryCount, target: .all)
                sidebarRow(icon: "tray", label: Copy.sidebarUnfiled, count: libraryStats.unfiledCount, target: .unfiled)
                if libraryStats.duplicatePhotoCount > 0 {
                    sidebarRow(icon: IconNames.docOnDoc, label: Copy.sidebarDuplicates, count: libraryStats.duplicatePhotoCount, target: .duplicates, iconColor: SidebarStyle.iconColorDuplicate)
                }
                sidebarRow(icon: IconNames.clockArrowCirclepath, label: Copy.sidebarRecent7Days, count: libraryStats.recent7DaysCount, target: .recent7Days, iconColor: SidebarStyle.iconColorRecent)
                sidebarRow(icon: "externaldrive", label: Copy.sidebarLargeFiles, count: libraryStats.largeFilesCount, target: .largeFiles, iconColor: SidebarStyle.iconColorLarge)
                // V6.95.50: 最近删除 内嵌在 '更多项目' 段底部, 跟 DisclosureGroup 展开同步
                // V6.P6.1 (Phase 6 sidebar/trash 打磨, 2026-07-07): Trash row 加 retentionDays 副 caption
                //   范式: macOS Sonoma+ Photos 真版 Trash 行为 — 选中显示 "30 天后清除" 副提示
                //   视觉: 跟 count 同列, .tertiary 配色, monospaced 10pt 让数字紧凑对齐
                //   settings.trashRetentionDays 由 settingsView GeneralSettingsView 配 (V6.36.x), 默认 30 天
                sidebarRow(
                    icon: "trash",
                    label: Copy.sidebarRecentlyDeleted,
                    count: libraryStats.trashedCount,
                    target: .recentlyDeleted,
                    iconColor: libraryStats.trashedCount > 0 ? SidebarStyle.iconColorTrash : nil,
                    subtitle: Copy.trashRetentionDays(model.settings.trashRetentionDays)
                )
                .dropDestination(for: URL.self) { urls, _ in
                    handleTrashDrop(urls: urls)
                } isTargeted: { isTargeted in
                    isTrashDropTargeted = isTargeted
                }
                .background(
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(isTrashDropTargeted ? Surface.warningOrange.opacity(0.28) : Color.clear)
                        .padding(-4)
                )
                .animation(Animations.interactive, value: isTrashDropTargeted)
            } label: {
                SidebarSectionHeader(Copy.sidebarMoreItems, isExpanded: $isMoreExpanded)
            }

            // ─── 相簿 (智能文件夹 + 我的文件夹, Photos 真版命名) ───
            DisclosureGroup(isExpanded: $isAlbumsExpanded) {
                // 智能文件夹 (内嵌 DisclosureGroup 保持子段折叠独立)
                DisclosureGroup(isExpanded: $isSmartFoldersExpanded) {
                    ForEach(smartFolders) { sf in
                        smartFolderRow(sf)
                    }
                    SidebarFooterButton(action: onCreateSmartFolder) {
                        Label(Copy.sidebarNewSmartFolder, systemImage: IconNames.sparkles)
                    }
                    .accessibilityLabel(Copy.sidebarNewSmartFolder)
                } label: {
                    SidebarSectionHeader(Copy.sidebarSectionSmartFolders, isExpanded: $isSmartFoldersExpanded)
                }

                // 我的文件夹
                // V6.95.10 (V-4 P2 T12): folder 拖拽排序
                //   .onMove 接 source/destination IndexSet/Int, moveFolders 更新 order
                //   拖动期间 EditMode 必须 .active (用 EditButton 切换)
                DisclosureGroup(isExpanded: $isFoldersExpanded) {
                    ForEach(folders) { folder in
                        folderSidebarRow(folder)
                    }
                    .onMove(perform: moveFolders)
                    SidebarFooterButton {
                        newFolderName = ""
                        showingNewFolderAlert = true
                    } label: {
                        Label(Copy.newFolder, systemImage: IconNames.plusCircle)
                    }
                    .accessibilityLabel(Copy.newFolder)
                } label: {
                    SidebarSectionHeader(Copy.sidebarSectionFolders, isExpanded: $isFoldersExpanded)
                }
            } label: {
                SidebarSectionHeader(Copy.sidebarSectionAlbums, isExpanded: $isAlbumsExpanded)
            }

            // ─── 标签 ───
            DisclosureGroup(isExpanded: $isTagsExpanded) {
                // V6.95.10: tag 拖拽排序
                ForEach(tags) { tag in
                    sidebarRow(
                        icon: "tag",
                        label: tag.name,
                        count: PhotoStats.inLibraryCount(tag),
                        target: .tag(tag.id),
                        iconColor: Color(hex: tag.colorHex)
                    )
                    .contextMenu {
                        Button(role: .destructive) {
                            deleteTag(tag)
                        } label: {
                            Label(Copy.deleteTag, systemImage: IconNames.trash)
                        }
                    }
                }
                .onMove(perform: moveTags)

                SidebarFooterButton {
                    newTagName = ""
                    showingNewTagAlert = true
                } label: {
                    Label(Copy.newTag, systemImage: IconNames.plusCircle)
                }
                .accessibilityLabel(Copy.newTag)
            } label: {
                SidebarSectionHeader(Copy.sidebarSectionTags, isExpanded: $isTagsExpanded)
            }

            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }  // 2026-06-29: 最近删除 已内嵌到 "更多项目" DisclosureGroup 内部, 此处不重复

        // V6.95.10 (V-4 P2 T12): 一次性回填 — 旧数据 order 全 0 时按 createdAt 顺序赋值
        //   V6.68/V6.75 教训: 不用 custom migration stage, 改 runtime 回填 (SwiftData 自动持久化)
        .onAppear { scheduleBackfillSortOrderIfNeeded() }
        // V6.95.8.3 (V-5 T9): macOS 删 .listSectionSpacing — iOS-only API
        //   SwiftUI 源码 @available(macOS, unavailable) — macOS 完全不可用
        //   之前 3 次 hotfix (.md / .standard / .default) 都错 — API 本身 macOS 不存在
        //   macOS List 走 NSTableView, section 间距靠 SwiftUI 自身 layout (0pt)
        //   Photos 真版 macOS sidebar: section 间 0pt 间距, section 边界靠 SidebarSectionHeader
        //     顶/底 padding 视觉断行 (已有, V6.96 加 12pt 上下)
        //   删 .listSectionSpacing 整段, T9 撤回 — 视觉上 V6.96 已加的 12pt 顶/底 padding 足够
        // V6.96: 顶部 + 底部 padding — 跟 macOS 真版 sidebar 一致 (breathing room)
        //   之前 List 顶/底贴 sidebar 边缘, 视觉上挤
        //   12pt 上下 — macOS Sonoma+ System Settings sidebar 顶/底 padding 标准
        .padding(.top, Spacing.md)
        .padding(.bottom, Spacing.md)
        // V5.51: "图馆" → "图库" typo 修复 + 走 Term.library 字典
        // V6.95.10 (V-4 P2 T12): 删 EditButton (macOS 不可用 EditMode)
        //   改用 List .onMove + macOS 14+ List trackpad 拖动支持 (按住 row 直接拖)
        //   用户无需切模式, 直觉拖拽 (Finder 真版行为)
        .navigationTitle(Term.library)

        .alert(Copy.newFolder, isPresented: $showingNewFolderAlert) {
            TextField(Copy.folderNamePlaceholder, text: $newFolderName)
            Button(Copy.cancel, role: .cancel) {}
            Button(Copy.create) { createFolder() }
        }

        .alert(Copy.newTag, isPresented: $showingNewTagAlert) {
            TextField(Copy.tagNamePlaceholder, text: $newTagName)
            Button(Copy.cancel, role: .cancel) {}
            Button(Copy.create) { createTag() }
        }
    }

    func scheduleBackfillSortOrderIfNeeded() {
        Task { @MainActor in
            backfillSortOrderIfNeeded()
        }
    }
}
