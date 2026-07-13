//
//  SettingsView+Advanced.swift
//  ImageGallery
//
//  高级分类设置页，集中放置维护动作。
//
//  4 actions:
//   1) 清理缩略图缓存 — 通过 Notification.Name.clearThumbnailCacheRequested
//   2) 重建缩略图缓存 — 通过 Notification.Name.rebuildThumbnailCacheRequested
//   3) 重建数据库索引 — 通过 Notification.Name.rebuildIndexRequested
//   4) 打开日志目录 — NSWorkspace 直接打开, 不走 notification
//
//  关联字段:
//   - NotificationCenter (Notification.Name ext SettingsView+Types.swift)
//   - Copy (Models/UI/Copy+SettingsPage.swift) — 4 action title/subtitle
//

import Foundation
import SwiftUI
import AppKit  // NSWorkspace 打开日志目录

// MARK: - 高级分类
struct AdvancedSettingsView: View {
    // 维护动作仍走 NotificationCenter，因为 Settings 不持有 ContentViewModel。
    //   ContentViewModel 监听 .clearThumbnailCacheRequested / .rebuildThumbnailCacheRequested / .rebuildIndexRequested
    //   打开日志目录走 NSWorkspace 直接打开, 不需要 view model

    var body: some View {
        Form {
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
                        // 走 Application Support/ImageGallery/Logs/；找不到时回退到 Application Support/ImageGallery。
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
        .formStyle(.grouped)
    }
}
