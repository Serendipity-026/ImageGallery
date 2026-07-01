//
//  FileSizeFormatter.swift
//  ImageGallery
//
//  V6.146 (R-19 P2-6 启动: Common helpers 5-10 funcs): Int64 → "1.2 MB" 字符串统一 helper
//  抽自 ViewMode.swift:206-211 + DetailView.swift:394-399 两个完全重复的 ByteCountFormatter setup
//  统一 allowedUnits ([.useMB, .useKB]) + countStyle (.file), 跟 V6.140/V6.144 范式一致
//  0 业务逻辑改动 — 仅抽 helper + 改 3 caller
//

import Foundation

/// V6.146: 统一 file size 格式化 — 消除 ViewMode/DetailView 2 处重复 ByteCountFormatter setup
///   - 之前: 2 个 `private func formatFileSize(_ size: Int64) -> String` 完全一样
///   - 现在: 1 个 static func, 3 个 caller (ViewMode / DetailInfoCard / 未来 view) 统一调
///   - 行为 0 改: 同样的 allowedUnits / countStyle, 同样 ByteCountFormatter 默认 locale (跟随系统)
enum FileSizeFormatter {
    /// V6.146: Int64 字节数 → 人类可读 "1.2 MB" / "876 KB"
    ///   - 1024 进制 (file countStyle 默认), KB+MB 双 unit (避免 GB 误用 + 0 bytes 显示问题)
    ///   - locale = autoupdatingCurrent (跟 ByteCountFormatter 默认), 跟随系统语言
    ///   - 负数 / 0 行为: ByteCountFormatter 自己处理 (0 → "0 bytes" 或 "0 KB" 视 unit)
    static func format(_ size: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}
