//
//  SettingsView+About.swift
//  ImageGallery
//
//  V6.155.3: 抽 struct AboutSettingsView → 独立 file
//    - 关于设置: 3 段分组 (Header / Information / Footer) — 跟 macOS Sonoma+ System Settings About 真版一致
//    - 跟 V6.144 Copy 范式一致: 纯 struct View 整块抽到独立 file
//    - 主 file 117 → 18 (-99 行, -85%)
//    - 业务 0 改动, 引用方 AboutSettingsView() 不变
//

import SwiftUI

// MARK: - 关于
// V6.90.0: 重构为 3 段分组 — Header (app icon + 名称 + 版本) / Information (链接 + 系统信息) / Footer (版权)
//   跟 macOS Sonoma+ System Settings About 真版 3 段布局一致
struct AboutSettingsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            // === Header section ===
            // 标准 macOS 关于布局 — app icon + 名称 + 版本左对齐
            HStack(spacing: Spacing.lg) {
                if let appIcon = NSApp.applicationIconImage {
                    Image(nsImage: appIcon)
                        .resizable()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.appIcon, style: .continuous))
                }
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(Copy.appName)
                        .font(Typography.title)
                    Text(AppVersion.current.displayString)
                        .font(Typography.body)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // === Information section ===
            // V6.90.0: 合并链接 + 系统信息 2 个 section 为 1 个 "Information" section
            //   视觉分组跟 macOS Sonoma+ System Settings About 真版一致 (header + information + footer)
            // V6.88.4: 3 个 link 全部统一 row 模式 (icon + title + Spacer + arrow.up.right.square.tertiary)
            SettingsSection(title: Copy.settingsLinksTitle, subtitle: nil) {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    // V6.88.4: projectHomepage row — icon "house" + title + arrow
                    safeExternalLink(SettingsLinks.projectHomepage) {
                        HStack(spacing: Spacing.sm) {
                            Image(systemName: IconNames.house)
                                .foregroundStyle(.secondary)
                            Text(Copy.settingsProjectHomepage)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: IconNames.arrowUpRightSquare)
                                .font(Typography.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    // V6.86.5: helpDocs row — icon questionmark.circle + title + arrow (V6.88.4 跟其他统一)
                    safeExternalLink(SettingsLinks.helpDocs) {
                        HStack(spacing: Spacing.sm) {
                            Image(systemName: IconNames.questionmarkCircle)
                                .foregroundStyle(.secondary)
                            Text(Copy.settingsHelpDocs)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: IconNames.arrowUpRightSquare)
                                .font(Typography.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .help(Copy.settingsHelpTooltip)
                    // V6.88.4: issueTracker row — icon exclamationmark.bubble + title + arrow
                    safeExternalLink(SettingsLinks.issueTracker) {
                        HStack(spacing: Spacing.sm) {
                            Image(systemName: IconNames.exclamationmarkBubble)
                                .foregroundStyle(.secondary)
                            Text(Copy.settingsIssueTracker)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: IconNames.arrowUpRightSquare)
                                .font(Typography.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    // V6.90.0: macOS 版本信息 合并到 Links section 内 — 跟 macOS 真版 "Information" section 一致
                    Divider()
                        .padding(.vertical, Spacing.xs)
                    HStack {
                        Text(Copy.settingsAboutMacOSVersionLabel)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(ProcessInfo.processInfo.operatingSystemVersionString)
                            .font(Typography.captionMono)
                            .foregroundStyle(Surface.textSecondary)
                    }
                }
            }

            // === Footer section ===
            // 版权 section — 多行文字, 保留 SettingsSection 容器
            SettingsSection(title: Copy.settingsCopyrightTitle, subtitle: nil) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(Copy.settingsCopyright)
                        .font(Typography.body)
                    Text(Copy.builtWithStack)
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                }
            }
        }
    }
}
