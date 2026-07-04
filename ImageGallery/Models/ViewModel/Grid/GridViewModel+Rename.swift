//
//  GridViewModel+Rename.swift
//  ImageGallery
//
//  V6.139.1: 抽 批量重命名 (batchRename + prepareRenamePlans + executeRenamePlans + RenamePlan) → GridViewModel+Rename.swift
//    跟 V6.138.1-7 AppleScriptCommands+{Open,Import,...} 范式一致 — 1 file 拆 5 file
//    GridViewModel+BatchRename 5 子业务 (rename / rating / addTag / export / trash) 抽 5 file
//    抽 1 段 (L12-L175, 164 行) — 批量重命名业务
//    含: P4.2 MARK + batchRename 主体 + 2 helper (prepareRenamePlans + executeRenamePlans) + RenamePlan nested type
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - GridViewModel (主 file + 跨 file extension 共享 instance) — batchRename 是 GridViewModel 成员方法
//    - selectedPhotosInVisible (GridViewModel) — batchRename 调
//    - undoManager (GridViewModel) — executeRenamePlans 调
//    - modelContext (GridViewModel @Environment) — executeRenamePlans 调
//    - ToastManager (Model layer) — 失败 toast
//    - RenamePlan nested type — private struct, 跟 batchRename 强耦合, 一起抽
//    - BatchRenameTemplate (V6.67 抽) — {n} {n:N} {originalName} 模板
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    // MARK: - P4.2: 批量重命名
    /// 模板: {n} {n:N} {originalName} (见 BatchRenameTemplate)
    /// - 规划阶段: prepareRenamePlans 渲染 + 去重 (within-batch + on-disk 双层)
    /// - 执行阶段: executeRenamePlans 走 undoManager.registerAction, 单步撤销整批
    /// - 错误处理: per-photo try, 失败计数, 单次 toast 汇总 (V6.08 教训: 不静默)
    /// V6.67 (Q2 god method 拆分): 拆成 prepareRenamePlans + executeRenamePlans,
    ///   batchRename 主体从 125 行 → 22 行 (只有 wiring), 2 helper 各 30-50 行
    func batchRename(template: String) {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return }
        let trimmed = template.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        // 规划阶段: 渲染 + 去重 + 收集 Plan
        guard let result = prepareRenamePlans(template: trimmed, photos: photos) else { return }
        // 执行阶段: 注册 undoManager action + 弹 toast
        executeRenamePlans(plans: result.plans, collisionCount: result.collisionCount, modelContext: modelContext)
    }

    /// V6.67 (Q2): 批量重命名 — 规划阶段
    /// - 渲染 template + within-batch uniquify + on-disk collision check
    /// - V6.58 (audit P1.4): 撞名 _1.._9999 耗尽 → collisionCount++, 跳过这条 (其他 photo 仍 rename)
    /// - 返回 nil 表示没有可执行 plan (空 selection 或 template 全 fail)
    private func prepareRenamePlans(template: String, photos: [Photo]) -> (plans: [RenamePlan], collisionCount: Int)? {
        var collisionCount = 0
        var plans: [RenamePlan] = []
        var reserved = Set<String>()

        for (i, photo) in photos.enumerated() {
            let oldURL = photo.fileURL
            let oldFilename = photo.filename
            let ext = oldURL.pathExtension
            let originalBase = oldURL.deletingPathExtension().lastPathComponent

            // 1) render
            guard let rendered = try? BatchRenameTemplate.render(
                template: template, index: i + 1, totalCount: photos.count,
                originalFilename: originalBase
            ) else { continue }

            // 2) skip self-rename (template produces same name as original)
            if rendered == originalBase && ext == oldURL.pathExtension {
                reserved.insert("\(rendered).\(ext)")
                continue
            }

            // 3) uniquify (within-batch + on-disk)
            // V6.58 (audit P1.4): uniquify 现在 throws tooManyCollisions (极端 adversarial case)
            //   撞名 _1.._9999 都耗尽 → 跳过这条 (其他 photo 仍 rename), 弹 toast 告知用户
            let uniquifyResult: (baseName: String, ext: String)
            do {
                uniquifyResult = try BatchRenameTemplate.uniquify(
                    baseName: rendered, ext: ext, existingReserved: reserved,
                    onDiskCheck: { name in
                        let candidateURL = oldURL.deletingLastPathComponent()
                            .appendingPathComponent(name)
                        return FileManager.default.fileExists(atPath: candidateURL.path)
                    }
                )
            } catch BatchRenameTemplate.BatchRenameError.tooManyCollisions {
                collisionCount += 1
                continue
            } catch {
                // 其他 BatchRenameError (例如 unexpected 内部错误) — 跳过这条
                collisionCount += 1
                continue
            }
            let (finalBase, finalExt) = uniquifyResult
            reserved.insert("\(finalBase).\(finalExt)")
            plans.append(RenamePlan(
                photo: photo, oldURL: oldURL, oldFilename: oldFilename,
                newBase: finalBase, newExt: finalExt
            ))
        }
        guard !plans.isEmpty else { return nil }
        return (plans, collisionCount)
    }

    /// V6.67 (Q2): 批量重命名 — 执行阶段
    /// - 走 undoManager.registerAction, coalesceId="rename" 合并连续操作
    /// - per-photo try, 失败计数, 单次 toast 汇总
    private func executeRenamePlans(plans: [RenamePlan], collisionCount: Int, modelContext: ModelContext) {
        let count = plans.count
        // V6.36.3: coalesceId="rename" — 1s 内连续 batchRename 合并
        //   用 labeled closure 参数 (action/undo 显式 label) — coalesceId 必须在末位
        //   trailing closure 语法只能用在最后一个 closure 参数, 多个 closure 必须 labeled
        undoManager.registerAction(
            description: Copy.undoBatchRename(count),
            action: { [weak self] in
                var errors = 0
                // V6.165: 采集第一个 catch error, 最后 present 1 次 (避免 per-photo toast 爆斗)
                var firstError: Error?
                for p in plans {
                    let newURL = p.oldURL.deletingLastPathComponent()
                        .appendingPathComponent("\(p.newBase).\(p.newExt)")
                    do {
                        try FileManager.default.moveItem(at: p.oldURL, to: newURL)
                        p.photo.filename = "\(p.newBase).\(p.newExt)"
                        p.photo.fileURL = newURL
                    } catch {
                        // V6.165 (C21 收尾): 采集 firstError, 本地文件到 copy 报错后, errors += 1
                        //   最后 present(GalleryError.batchRenameFailed(underlying: firstError)) 1 次, 又保留 partial-fail count toast
                        Logger.imageIO.error("batchRename 失败: \(p.oldURL.lastPathComponent, privacy: .public) → \(newURL.lastPathComponent, privacy: .public) — \(error.localizedDescription, privacy: .public)")
                        if firstError == nil { firstError = error }
                        errors += 1
                    }
                }
                // V6.390 (P2 #2 修真根因 #7 修真根因): batchRename action SwiftData save 失败 toast
                //   修真根因前: modelContext.saveWithLog() 静默, save 失败 0 toast
                //     (V6.165 只修真根因 FileManager catch, SwiftData save 失败 0 路径)
                //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed NotificationCenter
                //     ContentView 监听 (V6.376 + V6.378 基础设施) → present(GalleryError.photoMetadataUpdateFailed(operation: .batchRename, ...)) toast
                //   范式: 跟 V6.382 DetailView+Mutations.renamePhoto action 同 [NotificationCenter 修真根因 修真根因] 1:1
                //   修真根因 0 业务变化: batchRename 业务 0 变化 (FileManager 修真根因 修真根因 修真根因 修真根因, SwiftData save 失败 修真根因 修真根因 修真根因 修真根因 修真根因)
                modelContext.saveWithLog { error in
                    NotificationCenter.default.post(
                        name: .photoMetadataUpdateFailed,
                        object: PhotoMetadataUpdateError(operation: .batchRename, underlying: error)
                    )
                }
                // V6.58 (audit P1.4): 报告 collisionCount (极端撞名 _1.._9999 耗尽)
                //   加在 errors 之前, 区分 "重命名失败" vs "找不到 unique 名字"
                if collisionCount > 0 {
                    self?.enqueueToastHandler(Copy.toastBatchRenameCollisions(collisionCount), .warning, .long, nil)
                }
                if errors > 0 {
                    // V6.165: 汇总 toast (走 Copy.toastBatchRenamePartialFail) + 首个 error present 1 次
                    self?.enqueueToastHandler(Copy.toastBatchRenamePartialFail(errors), .error, .long, nil)
                    if let firstError {
                        self?.core?.present(GalleryError.batchRenameFailed(underlying: firstError))
                    }
                } else if collisionCount == 0 {
                    self?.enqueueToastHandler(Copy.toastBatchRenameSuccess(count), .success, .long, nil)
                }
                _ = self
            },
            undo: { [weak self] in
                var undoErrors = 0
                // V6.165: undo 采集第一个 catch error, 最后 present 1 次
                var firstUndoError: Error?
                for p in plans.reversed() {
                    let newURL = p.oldURL.deletingLastPathComponent()
                        .appendingPathComponent("\(p.newBase).\(p.newExt)")
                    do {
                        try FileManager.default.moveItem(at: newURL, to: p.oldURL)
                        p.photo.filename = p.oldFilename
                        p.photo.fileURL = p.oldURL
                    } catch {
                        // V6.165: 采集 firstUndoError, 最后 present 1 次
                        Logger.imageIO.error("batchRename undo 失败: \(newURL.lastPathComponent, privacy: .public) → \(p.oldURL.lastPathComponent, privacy: .public) — \(error.localizedDescription, privacy: .public)")
                        if firstUndoError == nil { firstUndoError = error }
                        undoErrors += 1
                    }
                }
                // V6.390 (P2 #2 修真根因 #7 修真根因): batchRename undo SwiftData save 失败 toast — 跟 action 对称
                //   修真根因前: modelContext.saveWithLog() 静默
                //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed(operation: .batchRenameUndo, ...) signal
                //   范式: 跟 V6.382 DetailView+Mutations.renamePhoto undo 同 [NotificationCenter 修真根因 修真根因] 1:1
                //   修真根因 0 业务变化: undo 业务 0 变化
                modelContext.saveWithLog { error in
                    NotificationCenter.default.post(
                        name: .photoMetadataUpdateFailed,
                        object: PhotoMetadataUpdateError(operation: .batchRenameUndo, underlying: error)
                    )
                }
                if undoErrors > 0 {
                    // V6.165: 汇总 toast (走 Copy.toastBatchRenameUndoPartialFail) + 首个 error present 1 次
                    self?.enqueueToastHandler(Copy.toastBatchRenameUndoPartialFail(undoErrors), .error, .long, nil)
                    if let firstUndoError {
                        self?.core?.present(GalleryError.batchRenameFailed(underlying: firstUndoError))
                    }
                }
                _ = self
            },
            coalesceId: "rename"
        )
    }

    /// V6.67 (Q2): RenamePlan — 改名方案 (extracted from local struct in batchRename V6.58)
    /// 提到 file-scope 让 helper method 也能用
    private struct RenamePlan {
        let photo: Photo
        let oldURL: URL
        let oldFilename: String
        let newBase: String
        let newExt: String
    }
}
