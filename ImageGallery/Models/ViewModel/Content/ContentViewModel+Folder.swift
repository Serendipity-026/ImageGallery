//
//  ContentViewModel+Folder.swift
//  ImageGallery
//
//  V6.119.3: 抽 Folder/SmartFolder CRUD 3 func 到独立 file
//    - createFolderFromAlert: ⌘N 触发, 读 grid.newFolderName (UI 状态)
//    - createFolderFromName: V6.95.53 AppleScript 入口, 用 explicit parameter
//    - createSmartFolder: P4.1.1 SmartFolder 创建
//    跟 V6.119.1/2 (+Navigation/+Startup) 同范式 — 跨 file extension, 0 access control 调整
//
//  关联字段 (主 file):
//    - grid.newFolderName (GridViewModel, UI 状态)
//    - grid.smartFoldersCache (GridViewModel, @Query 缓存)
//    - sidebarSelection (主 file L91)
//    - Folder / SmartFolder (SwiftData @Model)
//    - Logger.app
//

import os  // V6.169: Logger.app
import Foundation
import SwiftUI
import SwiftData

extension ContentViewModel {

    /// ⌘N 触发的创建文件夹
    func createFolderFromAlert() {
        let trimmed = grid.newFolderName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return }
        // V6.176.3: 算 nextOrder, 跟 createSmartFolder 范式一致 — 避免新 folder 撞 order 0
        // 跟 V6.176.1 简化 backfill 配合: 旧 folder 全 0 → 回填; 新 folder 永不撞 0
        let nextOrder = (grid.folders.map(\.order).max() ?? -1) + 1
        let folder = Folder(name: trimmed, order: nextOrder)
        modelContext.insert(folder)
        // V6.355 (P2 业务 bug 复审 2 轮): save 失败走 present(GalleryError.folderOperationFailed) 修真根因
        //   跟 SidebarView+CRUD createFolder 同范式, 但 ContentViewModel.self 可直接 present (无 weak self)
        //   行为: sidebarSelection = .folder(folder.id) 移进 success guard, 失败不切 sidebar
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.folderOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return }
        // V6.08: 存 UUID 而非 @Model 引用
        sidebarSelection = .folder(folder.id)
        // V6.176.8: 加 log — 跟 createFolderFromName 范式一致, 方便 audit
        Logger.app.info("createFolderFromAlert \(trimmed, privacy: .public) — order \(nextOrder)")
    }

    /// V6.95.53 (V-8 P2): AppleScript "create folder" — 跳过 alert, 直接用传入 name
    ///   跟 createFolderFromAlert 同样 pattern (insert + save + auto-select)
    ///   区别: 不读 grid.newFolderName (UI 状态), 用 explicit parameter
    ///   失败: 空 name / modelContext nil → return false (AppleScript 端会判定)
    ///   返回: true (成功) / false (失败)
    @discardableResult
    func createFolderFromName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return false }
        // V6.176.3: 算 nextOrder, 跟 createFolderFromAlert / createSmartFolder 范式一致
        let nextOrder = (grid.folders.map(\.order).max() ?? -1) + 1
        let folder = Folder(name: trimmed, order: nextOrder)
        modelContext.insert(folder)
        // V6.355 (P2 业务 bug 复审 2 轮): 跟 createFolderFromAlert 同范式 — save 失败走 present
        //   区别: 返回 false (AppleScript 端会判定失败, 跟 V6.95.53 范式一致)
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.present(GalleryError.folderOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return false }
        // 跟 createFolderFromAlert 一样, auto-select 新 folder
        sidebarSelection = .folder(folder.id)
        Logger.app.info("V6.95.53: createFolderFromName \(trimmed, privacy: .public) — success")
        return true
    }

    /// P4.1.1: 创建智能文件夹 — V1 简化: 不走 undo (跟 Folder create 一致)
    ///   auto-select 跟 Photos.app Smart Album 范式一致
    func createSmartFolder(name: String, iconName: String, filterState: FilterState) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return }
        let nextOrder = (grid.smartFoldersCache.map(\.order).max() ?? -1) + 1
        let sf = SmartFolder(
            name: trimmed,
            iconName: iconName,
            filterState: filterState,
            order: nextOrder
        )
        modelContext.insert(sf)
        // V6.355 (P2 业务 bug 复审 2 轮): 跟 createFolderFromAlert 同范式 — save 失败走 present
        //   但 SmartFolder 不属于 folder/tag 范畴, 没对应 GalleryError case — 走 storageErrorMessage 兜底
        //   0 新增 GalleryError case (smartFolderOperationFailed 价值低, 1 caller, follow-up 留 V6.357+)
        let saved = modelContext.saveWithLog(onError: { [weak self] error in
            self?.storageErrorMessage = Copy.storageError
            Logger.app.error("V6.355: createSmartFolder save 失败: \(error.localizedDescription, privacy: .public)")
        })
        guard saved else { return }
        // P4.1.1: auto-select 刚创建的 smart folder
        sidebarSelection = .smartFolder(sf.id)
    }
}
