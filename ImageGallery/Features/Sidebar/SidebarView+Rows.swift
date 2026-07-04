//
//  SidebarView+Rows.swift
//  ImageGallery
//
//  Sidebar Row renderers (folder row + smart folder row) + SmartFolder helpers
//  V6.96.38.2: 从 SidebarView.swift 抽出 — 1 抽 74 行
//    - folderSidebarRow / smartFolderRow — Row 渲染统一 (Photos 真版风格)
//    - deleteSmartFolder / onCreateSmartFolder — 跟 rows 强耦合, 一起抽出
//  - @ViewBuilder 是 attribute 不影响 access level
//
//  V3.5.8：把 ForEach 里的复杂修饰符链抽出 (修类型检查超时)
//  V3.6.33：.onDrop(of: [.text]) → .dropDestination(for: URL.self) — 配对 .draggable(URL) 现代 API
//  V3.6.4：用 PhotoStats 排除 trashed (之前 folder.photos.count 包含 trashed 跟 grid 显示不一致)
//  V6.08：传 UUID 而非 @Model 引用 (SidebarSelection.folder(folder.id))
//  P4.1：智能文件夹 row — 跟 folderSidebarRow 类似, 用 .smartFolder(UUID) target
//  P4.1.1：count 实际算 (PhotoStats.smartFolderCount + sf.decodedFilter)
//   V6.11 教训一致: filtered() result 不用 photos input
//  P4.1.1：右键删除入口 (跟 folder 类似)
//  V6.74.3：saveWithLog 替代 try? modelContext.save()
//  V6.28：pendingSmartFolderFilter + showingNewSmartFolderSheet 在 model.grid
//

import os  // V6.169: Logger.app
import SwiftUI
import SwiftData

extension SidebarView {
    // V3.5.8：把 ForEach 里的复杂修饰符链抽出（修类型检查超时）
    @ViewBuilder
    func folderSidebarRow(_ folder: Folder) -> some View {
        sidebarRow(
            icon: folder.icon,
            label: folder.name,
            // V3.6.4：用 PhotoStats 排除 trashed 的（之前 folder.photos.count 包含 trashed，
            // 跟 grid 在 .folder 视图下显示的图数不一致）
            count: PhotoStats.inLibraryCount(folder),
            // V6.08: 传 UUID 而非 @Model 引用
            target: .folder(folder.id)
        )
        .background(folderDropHighlight(folder))
        // V3.6.33: .onDrop(of: [.text]) → .dropDestination(for: URL.self)
        // 配对 .draggable(URL) 现代 API 对
        .dropDestination(for: URL.self) { urls, _ in
            handlePhotoDrop(urls: urls, to: folder)
        } isTargeted: { isTargeted in
            if isTargeted {
                dropTargetFolderID = folder.id
            } else if dropTargetFolderID == folder.id {
                dropTargetFolderID = nil
            }
        }
        .contextMenu {
            Button(role: .destructive) {
                deleteFolder(folder)
            } label: {
                Label(Copy.deleteFolder, systemImage: IconNames.trash)
            }
        }
    }

    // P4.1: 智能文件夹 row — 跟 folderSidebarRow 类似, 但用 .smartFolder(UUID) target
    //   P4.1.1: count 实际算 (用 PhotoStats.smartFolderCount + sf.decodedFilter)
    @ViewBuilder
    func smartFolderRow(_ sf: SmartFolder) -> some View {
        sidebarRow(
            icon: sf.iconName,
            label: sf.name,
            // P4.1.1: 实际算 count — 跟 V6.11 教训一致, 用 filtered() result 不用 photos input
            count: PhotoStats.smartFolderCount(model.grid.allPhotos, smartFolderFilter: sf.decodedFilter),
            target: .smartFolder(sf.id)
        )
        // P4.1.1: 右键删除入口 (跟 folder 类似)
        .contextMenu {
            Button(role: .destructive) {
                deleteSmartFolder(sf)
            } label: {
                Label(Copy.sidebarDeleteSmartFolder, systemImage: IconNames.trash)
            }
        }
    }

    /// P4.1: 删除 SmartFolder — 跟 deleteFolder 类似, 从 modelContext 移除
    func deleteSmartFolder(_ sf: SmartFolder) {
        modelContext.delete(sf)
        // V6.365 (P2 #1 follow-up 修真根因 #5): save 失败走 present(GalleryError.smartFolderOperationFailed) 修真根因
        //   之前 V6.74.3: saveWithLog 失败仅 Logger.swiftData.error, UI 静默 (SmartFolder 没删但用户以为删了)
        //   修真根因: 跟 deleteFolder/deleteTag 同范式, .transient severity → 5s toast 提示
        //   行为: selection = .all 移进 success guard, 失败不切 sidebar (避免误导 — SmartFolder 还在 DB)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.smartFolderOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }
        // 如果当前 sidebarSelection 指向这个 SmartFolder, 自动切回 .all
        //  (因为下次访问时 fetch 返 nil, 见 ContentViewModel.currentSmartFolder)
        if selection == .smartFolder(sf.id) {
            selection = .all
        }
    }

    /// P4.1.1: 触发智能文件夹创建 sheet — 拿当前 model.filterState 作初值快照
    ///   snapshot 避免 sheet 打开后用户改 toolbar filter 干扰预览
    /// V6.28: pendingSmartFolderFilter + showingNewSmartFolderSheet 在 model.grid
    func onCreateSmartFolder() {
        model.grid.pendingSmartFolderFilter = model.filterState
        model.grid.showingNewSmartFolderSheet = true
    }
}
