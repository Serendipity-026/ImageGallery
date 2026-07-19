//
//  SettingsView+Advanced.swift
//  ImageGallery
//
//  高级分类设置页。只保留有完整生产执行路径的诊断动作。
//

import Foundation
import SwiftUI
import AppKit  // NSWorkspace 打开日志目录

// MARK: - 高级分类
struct AdvancedSettingsView: View {
    var body: some View {
        Form {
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
