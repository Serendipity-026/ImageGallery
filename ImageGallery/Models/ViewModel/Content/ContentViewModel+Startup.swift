//
//  ContentViewModel+Startup.swift
//  ImageGallery
//
//  V6.119.2: 抽启动钩子 3 func 到独立 file
//    - checkStorage: ContentView.task 调, 校验 PhotoStorage 可写性
//    - consumePendingPhotoId: ContentView.onAppear 调, 消费 URL scheme pending photo
//    - checkLegacyMigrationFailed: ContentView.onAppear 调, 检测旧 bookmark 迁移失败
//    跟 V6.119.1 (+Navigation) 同范式 — 跨 file extension, 0 access control 调整
//    主 file 留 MARK 注释占位 (V5.53 Core + Import funcs)
//
//  关联字段 (主 file):
//    - storageErrorMessage: String? (L116) 写; present(GalleryError.storageUnavailable) 写
//    - grid.visiblePhotos / grid.selection (GridViewModel 内)
//    - settings.legacyMigrationFailed (UserSettings)
//    - Logger.app
//

import os  // V6.169: Logger.app
import Foundation
import SwiftUI
import SwiftData

extension ContentViewModel {
    /// V4.11.0: 检查 Application Support/ImageGallery/Photos/ 目录可写性
    /// V6.161 (C21 错误处理统一): 改走 present(GalleryError.storageUnavailable) 收口
    ///   旧 V4.11.0: storageErrorMessage = nil / Copy.storageError
    ///   新: present(_:) 走 .persistent severity → storageErrorMessage = userMessage (banner 渲染)
    ///       nil 走 storageErrorMessage = nil (banner 隐藏, 跟旧行为一致)
    ///   0 视觉/行为变化, 1 行收口
    func checkStorage() {
        if PhotoStorage.shared.verifyStorage() {
            storageErrorMessage = nil
        } else {
            present(GalleryError.storageUnavailable)
        }
    }

    /// V6.95.53 (V-7.5 扩展): 消费 URL scheme pending photo ID
    ///   - 来源: ImageGalleryApp.handleOpenURL 解析 imagegallery://open?photoId=UUID 后写入 UserDefaults "V6.95.53.pendingPhotoId"
    ///   - 时机: ContentView onAppear (contentBodyModifiers 启动钩子) — 此时 modelContext + grid.visiblePhotos 已就绪
    ///   - 行为:
    ///     1. 读 UserDefaults key
    ///     2. 在 grid.visiblePhotos 找匹配 UUID
    ///     3. 找到 -> grid.selection = .selectingSingle(photo.id) (跟 goPrev/goNext / QuickLook 同 selection 真相源)
    ///     4. 找不到 -> log warning + toast 提示 (避免静默失败)
    ///     5. 总是删 key (one-shot: 每个 URL scheme 调用最多消费一次)
    ///   - UX: 找不到时弹 toast "未找到照片" (跟 macOS 真版 Photos "Open URL" 失败行为对齐)
    ///   - 跨重启: key 持久化, 用户 app 关闭再开 imagegallery://open?photoId=X 仍生效
    ///   - 风险 0: 读 + 删 UserDefaults, 跟其他 .pendingXxx key 同 pattern
    func consumePendingPhotoId() {
        let key = "V6.95.53.pendingPhotoId"
        guard let raw = UserDefaults.standard.string(forKey: key),
              let photoId = UUID(uuidString: raw) else {
            // key 不存在 / 格式非法 -> no-op (避免 stale key 干扰后续启动)
            if UserDefaults.standard.string(forKey: key) != nil {
                UserDefaults.standard.removeObject(forKey: key)
            }
            return
        }
        // 找到 photo (在当前 visible 视图内 — Library/Folder/Tag/Smart Folder/Duplicates 等)
        if let photo = grid.visiblePhotos.first(where: { $0.id == photoId }) {
            grid.selection = grid.selection.selectingSingle(photo.id)
            Logger.app.info("V6.95.53: consumed pendingPhotoId \(photoId, privacy: .public) — selected")
        } else {
            // photo 不在当前视图 (被 filter 隐藏 / 已删 / 回收站)
            // 不切 sidebar (避免改用户当前 filter), 弹 toast 提示
            enqueueToast(Copy.pendingPhotoNotFound, type: .warning)
            Logger.app.warning("V6.95.53: pendingPhotoId \(photoId, privacy: .public) not in visiblePhotos — toast")
        }
        // one-shot: 无论成功失败都删 key — 避免下次启动重复消费
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// V6.139: 检测旧 defaultImportLocation → bookmark 迁移失败
    ///   Settings.init() 启动期设 settings.legacyMigrationFailed = true
    ///   ContentView onAppear 调本方法 (跟 consumePendingPhotoId 同钩子)
    ///   - 弹 toast 告知用户去偏好设置重选导入位置
    ///   - 重置 false 避免重复 toast
    ///   - 风险 0: 跟 consumePendingPhotoId 同 pattern
    func checkLegacyMigrationFailed() {
        if settings.legacyMigrationFailed {
            settings.legacyMigrationFailed = false
            enqueueToast(Copy.legacyImportLocationMigrationFailed, type: .warning, duration: .long, undoAction: nil)
        }
    }
}
