//
//  SettingsView+Advanced.swift
//  ImageGallery
//
//  V6.303 (P0 大重构 — Settings 5 categories 步骤 5): 高级分类 4 维护 actions
//   跟 macOS System Settings "Advanced" 风格一致 — 4 维护按钮 (destructive 操作就近)
//
//  4 actions:
//   1) 清理缩略图缓存 — 通过 Notification.Name.clearThumbnailCacheRequested
//   2) 重建缩略图缓存 — 通过 Notification.Name.rebuildThumbnailCacheRequested
//   3) 重建数据库索引 — 通过 Notification.Name.rebuildIndexRequested
//   4) 打开日志目录 — NSWorkspace 直接打开, 不走 notification
//
//  关联字段:
//   - NotificationCenter (Notification.Name ext SettingsView+Types.swift V6.303 扩)
//   - Copy (Models/UI/Copy+SettingsPage.swift V6.299) — 4 action title/subtitle
//

import Foundation
import SwiftUI
import AppKit  // V6.303: NSWorkspace 打开日志目录

// MARK: - V6.303: 高级分类 (4 维护 actions, 跟 macOS System Settings "Advanced" 风格一致)
struct AdvancedSettingsView: View {
    // V6.303: 4 action 走 Notification, 不持有 ContentViewModel (跟 V6.39.0 .emptyTrashRequested 范式)
    //   ContentViewModel 监听 .clearThumbnailCacheRequested / .rebuildThumbnailCacheRequested / .rebuildIndexRequested
    //   打开日志目录走 NSWorkspace 直接打开, 不需要 view model

    var body: some View {
        // V6.92.2: VStack spacing Spacing.lg (16pt) — section 间 16pt 视觉分组
        VStack(alignment: .leading, spacing: Spacing.lg) {
            // 1) 清理缩略图缓存
            SettingsSection(
                title: Copy.settingsAdvancedClearCache,
                subtitle: Copy.settingsAdvancedClearCacheSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsAdvancedClearCache,
                    description: nil
                ) {
                    Button(Copy.settingsAdvancedClearCache) {
                        NotificationCenter.default.post(name: .clearThumbnailCacheRequested, object: nil)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
            }

            // 2) 重建缩略图缓存
            SettingsSection(
                title: Copy.settingsAdvancedRebuildThumbs,
                subtitle: Copy.settingsAdvancedRebuildThumbsSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsAdvancedRebuildThumbs,
                    description: nil
                ) {
                    Button(Copy.settingsAdvancedRebuildThumbs) {
                        NotificationCenter.default.post(name: .rebuildThumbnailCacheRequested, object: nil)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
            }

            // 3) 重建数据库索引
            SettingsSection(
                title: Copy.settingsAdvancedRebuildIndex,
                subtitle: Copy.settingsAdvancedRebuildIndexSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsAdvancedRebuildIndex,
                    description: nil
                ) {
                    Button(Copy.settingsAdvancedRebuildIndex) {
                        NotificationCenter.default.post(name: .rebuildIndexRequested, object: nil)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
            }

            // 4) 打开日志目录 (走 NSWorkspace, 不走 notification)
            SettingsSection(
                title: Copy.settingsAdvancedOpenLogs,
                subtitle: Copy.settingsAdvancedOpenLogsSubtitle
            ) {
                PhotosSettingRow(
                    title: Copy.settingsAdvancedOpenLogs,
                    description: nil
                ) {
                    Button(Copy.settingsAdvancedOpenLogs) {
                        // V6.303: 走 Application Support/ImageGallery/Logs/ (如果有)
                        //   找不到目录时回退到 Application Support 根目录
                        let fm = FileManager.default
                        let logsURL: URL
                        if let appSupport = try? fm.url(
                            for: .applicationSupportDirectory,
                            in: .userDomainMask,
                            appropriateFor: nil,
                            create: true
                        ) {
                            let candidate = appSupport.appendingPathComponent("ImageGallery/Logs", isDirectory: true)
                            if fm.fileExists(atPath: candidate.path) {
                                logsURL = candidate
                            } else {
                                logsURL = appSupport.appendingPathComponent("ImageGallery", isDirectory: true)
                            }
                        } else {
                            logsURL = URL(fileURLWithPath: NSHomeDirectory())
                        }
                        try? fm.createDirectory(at: logsURL, withIntermediateDirectories: true)
                        NSWorkspace.shared.activateFileViewerSelecting([logsURL])
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
            }
        }
    }
}
