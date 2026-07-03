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
        modelContext.saveWithLog()
        // V6.08: 存 UUID 而非 @Model 引用
        selection = .folder(folder.id)
    }

    func deleteFolder(_ folder: Folder) {
        modelContext.delete(folder)
        modelContext.saveWithLog()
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
        modelContext.saveWithLog()
        // V6.08: 存 UUID 而非 @Model 引用
        selection = .tag(tag.id)
    }

    func deleteTag(_ tag: Tag) {
        modelContext.delete(tag)
        modelContext.saveWithLog()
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
        modelContext.saveWithLog()
    }

    // V6.95.10: tag 拖拽 — 跟 moveFolders 同模式
    func moveTags(from source: IndexSet, to destination: Int) {
        var reordered = tags
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, tag) in reordered.enumerated() {
            tag.order = index
        }
        modelContext.saveWithLog()
    }
}
