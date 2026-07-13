//
//  ContentViewModel+Startup.swift
//  ImageGallery
//
//  Startup hooks for storage checks, URL handoff, and legacy migration warnings.
//

import os
import Foundation
import SwiftUI
import SwiftData

extension ContentViewModel {
    /// Checks that the app storage directory is writable.
    func checkStorage() {
        if PhotoStorage.shared.verifyStorage() {
            storageErrorMessage = nil
        } else {
            present(GalleryError.storageUnavailable)
        }
    }

    /// Consumes a one-shot pending photo ID written by the URL scheme handler.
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
        if let photo = grid.visiblePhotos.first(where: { $0.id == photoId }) {
            grid.selection = grid.selection.selectingSingle(photo.id)
            Logger.app.info("V6.95.53: consumed pendingPhotoId \(photoId, privacy: .public) — selected")
        } else {
            enqueueToast(Copy.pendingPhotoNotFound, type: .warning)
            Logger.app.warning("V6.95.53: pendingPhotoId \(photoId, privacy: .public) not in visiblePhotos — toast")
        }
        // one-shot: 无论成功失败都删 key — 避免下次启动重复消费
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// Shows a one-shot warning when a legacy import location could not be migrated.
    func checkLegacyMigrationFailed() {
        if settings.legacyMigrationFailed {
            settings.legacyMigrationFailed = false
            enqueueToast(Copy.legacyImportLocationMigrationFailed, type: .warning, duration: .long, undoAction: nil)
        }
    }
}
