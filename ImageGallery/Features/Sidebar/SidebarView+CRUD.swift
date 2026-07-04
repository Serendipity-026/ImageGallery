//
//  SidebarView+CRUD.swift
//  ImageGallery
//
//  Sidebar CRUD (folder/tag 创建删除 + move 重排)
//  V6.96.38: 从 SidebarView.swift 抽出 — 让主 file 收敛到 layout + 段渲染
//    - 60 行 CRUD 段完整抽出
//  - @State 留主 file 改 internal (跨 extension file 访问)
//
//  V6.08: 存 UUID 而非 @Model 引用 (selection = .folder(folder.id) 不是 .folder(folder))
//    修前: @Model 引用持久化到 UserDefaults 时对象可能已删除 → 引用 stale
//    修后: UUID 比较稳定
//  V6.95.10 (V-4 P2 T12): folder/tag 拖拽 — 更新 order 字段
//    SwiftData @Query 自动按 [order, createdAt] 重排, modelContext.saveWithLog() 持久化
//    macOS 14+ List .onMove 跟 trackpad 拖动集成, 用户按住 row 拖即可
//    顺序: 重新分配 order 让 list 保持单调递增 (0, 1, 2...) 避免 order 数值漂移
//  V6.11: newFolderName/newTagName 拆 2 个 @State — 之前 2 alert 共享 @State 互踩
//
//  抽出后 — CRUD 逻辑完全独立, 未来加 batch delete / smart folder 模板时范式清楚
//

import SwiftUI
import Foundation  // V6.169.19: CharacterSet.whitespaces (Swift 6 不 re-export)
import SwiftData

extension SidebarView {
    func createFolder() {
        let trimmed = newFolderName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let folder = Folder(name: trimmed)
        modelContext.insert(folder)
        // V6.355 (P2 业务 bug 复审 2 轮): save 失败走 present(GalleryError.folderOperationFailed) 修真根因
        //   之前 V6.95.1: saveWithLog() 失败仅 Logger.swiftData.error, UI 静默 (新 folder 没出现)
        //   现在: 走 C21 错误处理统一, .transient severity → 5s toast 提示用户具体原因
        //   行为: selection = .folder(folder.id) 移进 success guard, 失败不切 sidebar (避免误导)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.folderOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return }
        // V6.08: 存 UUID 而非 @Model 引用
        selection = .folder(folder.id)
    }

    func deleteFolder(_ folder: Folder) {
        modelContext.delete(folder)
        // V6.355 (P2 业务 bug 复审 2 轮): save 失败走 present(GalleryError.folderOperationFailed) 修真根因
        //   跟 createFolder 同范式, 失败不切 sidebar (避免误导 — folder 还在 DB 里 selection = .folder 仍 OK)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.folderOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }
        // V6.08: UUID 比较, 不再 .folder(Folder) .id 比较
        if case .folder(let id) = selection, id == folder.id {
            selection = .all
        }
    }

    func createTag() {
        let trimmed = newTagName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let randomColor = TagColors.presets.randomElement() ?? "#5B8FF9"
        let tag = Tag(name: trimmed, colorHex: randomColor)
        modelContext.insert(tag)
        // V6.355 (P2 业务 bug 复审 2 轮): 跟 createFolder 同范式 — save 失败走 present(GalleryError.tagOperationFailed)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.tagOperationFailed(operation: .create, underlying: error))
        })
        guard saved else { return }
        // V6.08: 存 UUID 而非 @Model 引用
        selection = .tag(tag.id)
    }

    func deleteTag(_ tag: Tag) {
        modelContext.delete(tag)
        // V6.355 (P2 业务 bug 复审 2 轮): 跟 createTag 同范式 — save 失败走 present(GalleryError.tagOperationFailed)
        let saved = modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.tagOperationFailed(operation: .delete, underlying: error))
        })
        guard saved else { return }
        // V6.08: UUID 比较
        if case .tag(let id) = selection, id == tag.id {
            selection = .all
        }
    }

    // V6.95.10 (V-4 P2 T12): folder 拖拽 — 更新 order 字段
    //   SwiftData @Query 自动按 [order, createdAt] 重排, modelContext.saveWithLog() 持久化
    //   macOS 14+ List .onMove 跟 trackpad 拖动集成, 用户按住 row 拖即可
    //   顺序: 重新分配 order 让 list 保持单调递增 (0, 1, 2...) 避免 order 数值漂移
    func moveFolders(from source: IndexSet, to destination: Int) {
        var reordered = folders
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, folder) in reordered.enumerated() {
            folder.order = index
        }
        // V6.388 (P2 #2 修真根因 #7 修真根因): folder reorder save 失败修真根因
        //   修真根因前: folder.order = index + modelContext.saveWithLog() 静默, save 失败 0 toast (reorder 0 生效但 0 错误提示)
        //   修真根因后: saveWithLog(onError:) 发 present(GalleryError.folderOperationFailed(operation: .reorder, underlying: err))
        //   跟 V6.355 createFolder/deleteFolder 同范式, 复用 [weak model] 修真根因 修真根因 修真根因 修真根因
        //   severity = .transient 5s toast
        //   0 业务变化: reorder 业务 0 变化
        modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.folderOperationFailed(operation: .reorder, underlying: error))
        })
    }

    // V6.95.10: tag 拖拽 — 跟 moveFolders 同模式
    func moveTags(from source: IndexSet, to destination: Int) {
        var reordered = tags
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, tag) in reordered.enumerated() {
            tag.order = index
        }
        // V6.388 (P2 #2 修真根因 #7 修真根因): tag reorder save 失败修真根因 — 跟 moveFolders 同范式
        //   修真根因前: tag.order = index + modelContext.saveWithLog() 静默
        //   修真根因后: saveWithLog(onError:) 发 present(GalleryError.tagOperationFailed(operation: .reorder, underlying: err))
        //   0 业务变化: tag reorder 业务 0 变化
        modelContext.saveWithLog(onError: { [weak model] error in
            model?.present(GalleryError.tagOperationFailed(operation: .reorder, underlying: error))
        })
    }
}
