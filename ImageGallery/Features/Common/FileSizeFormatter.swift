//
//  FileSizeFormatter.swift
//  ImageGallery
//
//  V6.146 (R-19 P2-6 启动: Common helpers 5-10 funcs): Int64 → "1.2 MB" 字符串统一 helper
//  抽自 ViewMode.swift:206-211 + DetailView.swift:394-399 两个完全重复的 ByteCountFormatter setup
//  统一 allowedUnits ([.useMB, .useKB]) + countStyle (.file), 跟 V6.140/V6.144 范式一致
//  V6.189.1 (audit polish): 加 private static let byteFormatter cache — 1 次 init 永久复用
//   - 范式: 跟 V6.188.2 DateFormatters static let 一致
//   - 之前: 每次 format() 调用 new ByteCountFormatter (locale init + unit config)
//   - 现在: static let 懒加载, thread-safe, 进程级单例
//   - 0 业务逻辑改动, 0 视觉/行为变化
//  0 业务逻辑改动 — 仅抽 helper + 改 3 caller
//

import Foundation

/// V6.146: 统一 file size 格式化 — 消除 ViewMode/DetailView 2 处重复 ByteCountFormatter setup
///   - 之前: 2 个 `private func formatFileSize(_ size: Int64) -> String` 完全一样
///   - 现在: 1 个 static func, 3 个 caller (ViewMode / DetailInfoCard / 未来 view) 统一调
///   - 行为 0 改: 同样的 allowedUnits / countStyle, 同样 ByteCountFormatter 默认 locale (跟随系统)
/// V6.189.1: 加 private static let byteFormatter cache — 避免每次 format() new
enum FileSizeFormatter {
    /// V6.189.1: ByteCountFormatter static cache — 1 次 init, 永久复用
    ///   跟 V6.188.2 DateFormatters.monthKey 范式一致 (static let 懒加载 + thread-safe)
    ///   config: allowedUnits [.useMB, .useKB] + countStyle .file, 跟 V6.146 行为完全一致
    private static let byteFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useMB, .useKB]
        f.countStyle = .file
        return f
    }()

    /// V6.146: Int64 字节数 → 人类可读 "1.2 MB" / "876 KB"
    ///   - 1024 进制 (file countStyle 默认), KB+MB 双 unit (避免 GB 误用 + 0 bytes 显示问题)
    ///   - locale = autoupdatingCurrent (跟 ByteCountFormatter 默认), 跟随系统语言
    ///   - 负数 / 0 行为: ByteCountFormatter 自己处理 (0 → "0 bytes" 或 "0 KB" 视 unit)
    static func format(_ size: Int64) -> String {
        byteFormatter.string(fromByteCount: size)
    }
}
