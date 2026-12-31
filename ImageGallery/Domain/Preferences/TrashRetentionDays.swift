//
//  TrashRetentionDays.swift
//  ImageGallery
//
//  Trash auto-cleanup retention options.
//

import Foundation

/// 回收站自动清理时长配置。
/// 1/7/30/90 天，默认 30 天（在 SettingsView 里可改）
enum TrashRetentionDays: Int, CaseIterable, Identifiable, Hashable {
    case oneDay = 1
    case sevenDays = 7
    case thirtyDays = 30
    case ninetyDays = 90

    var id: Int { rawValue }
    /// 走 Copy.Models.trashRetentionDays(days:) 保持不同语言的 word order 可控。
    var displayName: String { Copy.Models.trashRetentionDays(rawValue) }

    static var defaultValue: TrashRetentionDays { .thirtyDays }
}
