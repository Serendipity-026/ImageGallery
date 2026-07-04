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

//  V6.382 (P2 #2 修真根因 #7 修真根因): 修真根因 6 site 静默 saveWithLog → saveWithLog(onError:) + NotificationCenter
//    修真根因前: removeTag/renamePhoto/createAndAddTag 的 action + undo 6 个 saveWithLog() 全静默
//      - SwiftData save 失败 (DB corruption / disk full) 用户 0 提示
//      - tag/rename 业务看似成功, 实际 SwiftData 落库失败 → 重启数据丢失
//    修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed NotificationCenter
//      ContentView 监听 (V6.376 + V6.378 基础设施) → present(GalleryError.photoMetadataUpdateFailed) toast
//    6 site 修真根因: removeTag action/undo + renamePhoto action/undo + createAndAddTag action/undo
//    operation 分配: tag 走 .addTag / .removeTag, rename 走新 .rename case (AppError.swift 加 case)
//    范式 1:1 复用 V6.376 + V6.380 CellContextMenuModifier 修真根因, 0 4 层 closure plumbing
//    修真根因 0 业务变化: tag/rename 业务 0 变化 (deletePhoto 走 RecycleBinService 不修真根因此 file)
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
            // V6.382 (P2 #2 修真根因 #7 修真根因): removeTag action SwiftData save 失败 toast
            //   修真根因前: photo.tags.removeAll + modelContext.saveWithLog() 静默, save 失败 0 toast
            //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed NotificationCenter
            //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed(operation: .removeTag, ...)) toast
            //   范式: 跟 V6.376 CellContextMenuModifier tag 修真根因 1:1 (复用 V6.376 基础设施)
            photo.tags.removeAll { $0.id == tag.id }
            modelContext.saveWithLog { error in
                NotificationCenter.default.post(
                    name: .photoMetadataUpdateFailed,
                    object: PhotoMetadataUpdateError(operation: .removeTag, underlying: error)
                )
            }
        } undo: {
            // V6.382: removeTag undo 同步修真根因 — action 修真根因后, undo 也修真根因 (对称)
            //   修真根因前: photo.tags.append + modelContext.saveWithLog() 静默
            //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed signal
            photo.tags.append(tag)
            modelContext.saveWithLog { error in
                NotificationCenter.default.post(
                    name: .photoMetadataUpdateFailed,
                    object: PhotoMetadataUpdateError(operation: .addTag, underlying: error)
                )
            }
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
                // V6.382 (P2 #2 修真根因 #7 修真根因): renamePhoto action SwiftData save 失败 toast
                //   修真根因前: target.filename = trimmed + modelContext.saveWithLog() 静默, save 失败 0 toast
                //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed NotificationCenter
                //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed(operation: .rename, ...)) toast
                //   范式: 跟 V6.376 CellContextMenuModifier + V6.380 DetailView 修真根因 1:1
                //   修真根因 0 业务变化: rename 业务 0 变化 (文件已 moveItem 成功, 只修真根因 SwiftData save 失败提示)
                target.filename = trimmed
                target.fileURL = newURL
                modelContext.saveWithLog { error in
                    NotificationCenter.default.post(
                        name: .photoMetadataUpdateFailed,
                        object: PhotoMetadataUpdateError(operation: .rename, underlying: error)
                    )
                }
            } catch {
                onError(Copy.renameFailed(trimmed))
            }
        } undo: {
            // 撤销：磁盘重命名回 + SwiftData 回滚
            do {
                try FileManager.default.moveItem(at: newURL, to: oldURL)
                // V6.382: renamePhoto undo 同步修真根因 — action 修真根因后, undo 也修真根因 (对称)
                //   修真根因前: target.filename = oldFilename + modelContext.saveWithLog() 静默
                //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed signal
                target.filename = oldFilename
                target.fileURL = oldURL
                modelContext.saveWithLog { error in
                    NotificationCenter.default.post(
                        name: .photoMetadataUpdateFailed,
                        object: PhotoMetadataUpdateError(operation: .rename, underlying: error)
                    )
                }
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
            // V6.382 (P2 #2 修真根因 #7 修真根因): createAndAddTag action SwiftData save 失败 toast
            //   修真根因前: photo.tags.append + modelContext.saveWithLog() 静默, save 失败 0 toast
            //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed NotificationCenter
            //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed(operation: .addTag, ...)) toast
            //   范式: 跟 V6.376 CellContextMenuModifier + V6.382 removeTag 修真根因 1:1
            photo.tags.append(tagToAdd)
            modelContext.saveWithLog { error in
                NotificationCenter.default.post(
                    name: .photoMetadataUpdateFailed,
                    object: PhotoMetadataUpdateError(operation: .addTag, underlying: error)
                )
            }
        } undo: {
            // V6.382: createAndAddTag undo 同步修真根因 — action 修真根因后, undo 也修真根因 (对称)
            //   修真根因前: photo.tags.removeAll + modelContext.saveWithLog() 静默
            //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed signal
            photo.tags.removeAll { $0.id == tagToAdd.id }
            modelContext.saveWithLog { error in
                NotificationCenter.default.post(
                    name: .photoMetadataUpdateFailed,
                    object: PhotoMetadataUpdateError(operation: .removeTag, underlying: error)
                )
            }
        }
    }

    // ─── 删除图片（V3.6：走 RecycleBinService.recycle，移到回收站）───
    func deletePhoto() {
        RecycleBinService(storage: .shared, modelContext: modelContext).recycle(photo)
        onDelete()
    }
}
