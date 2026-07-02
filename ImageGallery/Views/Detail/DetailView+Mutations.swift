//
//  DetailView+Mutations.swift
//  ImageGallery
//
//  Detail mutations (4 个: removeTag/renamePhoto/createAndAddTag/deletePhoto)
//  V6.96.39: 从 DetailView.swift 抽出 — 1 抽 96 行
//    - 4 个 mutation method 独立, 跟 V6.96.38 SidebarView+CRUD 范式一致
//    - 未来加 batch delete / multi-photo mutations 时范式清楚
//  - @State / property 留主 file (property wrapper 不能 extension 内 declare)
//
//  V3.5 Phase 2：移除标签 / 重命名 / 创建并添加标签都支持撤销 (走 ImageGalleryUndoManager)
//  V3.6：删除图片走 RecycleBinService.recycle (软删, 移到回收站, 可恢复)
//  V6.08: 文件 rename 失败不能静默 (之前 try? + 写 SwiftData → 孤儿文件, 现在 do/catch + toast)
//  V6.58 (audit P1.3): 用 renameTarget (alert-open 时 capture) 而非当前 photo,
//   修复 ← → 切换 photo 期间 alert 还在 → 改错照片数据丢失 bug
//  V6.95.0: 避免重名时给用户提示 (之前静默 return 让用户困惑)
//  V6.95.0: 重命名撤销失败时 onError 提示 (撤销失败文件状态跟 SwiftData 不一致)
//
//  抽出后 — mutations 业务逻辑独立, 主 file 只剩 property + @State + body + 4 card wrapper + formatDate
//

import SwiftUI
import Foundation  // V6.169.1: CharacterSet.whitespaces
import SwiftData  // V6.169.6: modelContext.insert

extension DetailView {
    // ─── 移除标签（V3.5 Phase 2：支持撤销）───
    func removeTag(_ tag: Tag) {
        undoManager?.registerAction(
            description: Copy.undoRemoveTag(tag.name)
        ) {
            photo.tags.removeAll { $0.id == tag.id }
            modelContext.saveWithLog()
        } undo: {
            photo.tags.append(tag)
            modelContext.saveWithLog()
        }
    }

    // ─── 重命名（V3.5 Phase 2：支持撤销 + 同步文件磁盘）───
    // V6.58 (audit P1.3): 用 renameTarget (alert-open 时 capture) 而非当前 photo
    //   修复 ← → 切换 photo 期间 alert 还在 → 改错照片数据丢失 bug
    func renamePhoto() {
        // V6.58: renameTarget 可能为 nil (用户 alert 中 dismiss 但仍点 confirm 边角案例)
        //   防御性 fallback 用 photo (虽然逻辑上不该发生)
        let target = renameTarget ?? photo
        let trimmed = newFileName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != target.filename else { return }

        // 快照：旧文件名 + 旧 URL (基于 renameTarget, 不是 photo)
        let oldFilename = target.filename
        let oldURL = target.fileURL
        let newURL = oldURL.deletingLastPathComponent().appendingPathComponent(trimmed)

        // V6.95.0: 避免重名时给用户提示 (之前静默 return 让用户困惑)
        if FileManager.default.fileExists(atPath: newURL.path) && newURL != oldURL {
            onError(Copy.renameTargetExists(trimmed))
            return
        }

        undoManager?.registerAction(
            description: Copy.undoRename(trimmed)
        ) {
            // V6.08: 文件 rename 失败不能静默——之前 try? + 写 SwiftData → 孤儿文件
            //   失败: 不更新 target.filename/fileURL, 弹 toast 通知用户
            do {
                try FileManager.default.moveItem(at: oldURL, to: newURL)
                target.filename = trimmed
                target.fileURL = newURL
                modelContext.saveWithLog()
            } catch {
                onError(Copy.renameFailed(trimmed))
            }
        } undo: {
            // 撤销：磁盘重命名回 + SwiftData 回滚
            do {
                try FileManager.default.moveItem(at: newURL, to: oldURL)
                target.filename = oldFilename
                target.fileURL = oldURL
                modelContext.saveWithLog()
            } catch {
                // 撤销失败: 文件状态跟 SwiftData 不一致——只能提示用户
                onError(Copy.renameFailed(oldFilename))
            }
        }
    }

    // ─── 创建并添加标签（V3.5 Phase 2：支持撤销）───
    func createAndAddTag() {
        let trimmed = newTagName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        // 先确定要添加的 tag（已存在的 or 新建的）
        let tagToAdd: Tag
        if let existing = allTags.first(where: { $0.name == trimmed }) {
            if photo.tags.contains(where: { $0.id == existing.id }) {
                return  // 已经加过了
            }
            tagToAdd = existing
        } else {
            let randomColor = TagColors.presets.randomElement() ?? "#5B8FF9"
            let newTag = Tag(name: trimmed, colorHex: randomColor)
            modelContext.insert(newTag)
            tagToAdd = newTag
        }

        // V3.5 Phase 2：注册撤销
        undoManager?.registerAction(
            description: Copy.undoAddTag(tagToAdd.name)
        ) {
            photo.tags.append(tagToAdd)
            modelContext.saveWithLog()
        } undo: {
            photo.tags.removeAll { $0.id == tagToAdd.id }
            modelContext.saveWithLog()
        }
    }

    // ─── 删除图片（V3.6：走 RecycleBinService.recycle，移到回收站）───
    func deletePhoto() {
        RecycleBinService(storage: .shared, modelContext: modelContext).recycle(photo)
        onDelete()
    }
}
