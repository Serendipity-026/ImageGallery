//
//  CopyNewKeyTests.swift
//  ImageGalleryTests
//
//  V6.62 (P3.1 + P3.2): 新 toast key 测试 — drag-drop fetch 失败提示
//  验证 Copy.toastBatchMoveFetchFailed 接受 reason 字符串并返回本地化结果
//

import Testing
import Foundation
@testable import ImageGallery

struct CopyNewKeyTests {

    @Test func toastBatchMoveFetchFailed_includesReason() {
        // 场景: drag-drop fetch 失败 (DB corruption), 用户看到具体原因
        let msg = Copy.toastBatchMoveFetchFailed("disk full")
        #expect(msg.contains("disk full"))
        #expect(msg.contains("失败") || msg.contains("fail"))
    }
}

// V6.167 (R-16 follow-up): 7 个 V6.127 之后新增 Copy key 补 en 翻译 — 防回归
//   7 key 走 xcstrings en 翻译 (V6.167 段 L8090+ 验证)
//   - legacyImportLocationMigrationFailed / markupSaveFailed / marqueeCountLabel
//   - pendingPhotoNotFound
//   - 放大缩略图 / 缩小缩略图 / 缩略图大小 (3 个 thumbnail size label)
extension CopyNewKeyTests {
    @Test func legacyImportLocationMigrationFailed_usesLocalizedCopy() {
        // V6.167: V6.139 加的 Copy key 当时 0 en, V6.167 补 "The legacy default import location could not be migrated. Please re-select in Preferences."
        let msg = Copy.legacyImportLocationMigrationFailed
        #expect(msg.contains("迁移") || msg.contains("migrated"))
    }

    @Test func markupSaveFailed_usesLocalizedCopy() {
        // V6.167: V6.161 加的 Copy key 当时 0 en, V6.167 补 "Markup save failed"
        // 跟 GalleryError.markupSaveFailed userMessage 走同一 i18n key
        let msg = Copy.markupSaveFailed
        #expect(msg.contains("标注") || msg.contains("Markup"))
    }

    @Test func pendingPhotoNotFound_usesLocalizedCopy() {
        // V6.167: V6.95.53 加的 Copy key 当时 0 en, V6.167 补 "The specified photo was not found. It may be in the Recycle Bin or outside the current filter."
        let msg = Copy.pendingPhotoNotFound
        #expect(msg.contains("照片") || msg.contains("photo"))
    }

    @Test func favoriteToolbarHelpDoesNotConflateFavoriteWithRating() {
        let help = Copy.toolbarFavoriteHelp
        #expect(!help.localizedCaseInsensitiveContains("rating"))
        #expect(!help.contains("评分"))
        #expect(!help.contains("評分"))
    }

    @Test func favoriteActionTitleDescribesTheNextAction() {
        #expect(Copy.favoriteActionTitle(isFavorite: false) == Copy.contextMenuFavorite)
        #expect(Copy.favoriteActionTitle(isFavorite: true) == Copy.contextMenuUnfavorite)
    }

    @Test func favoritePresentationShowsTheCurrentFavoriteState() {
        #expect(LibrarySelectionFavoritePresentation.iconName(isFavorite: false) == "heart")
        #expect(LibrarySelectionFavoritePresentation.iconName(isFavorite: true) == "heart.fill")
    }
}
