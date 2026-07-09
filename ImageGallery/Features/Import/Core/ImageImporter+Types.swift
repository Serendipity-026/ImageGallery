//
//  ImageImporter+Types.swift
//  ImageGallery
//
//  V6.142.1: 抽 ImageImporter 2 type (ImportProgress + ImportResult) → ImageImporter+Types.swift
//    跟 V6.140.1 SettingsView+Types / V6.41 Copy+Core 范式一致 — 跨 file 抽共享 type 段
//    抽 2 段 (L14-L32 + L336-L345, 共 29 行) — 进度 / 结果 type
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - ImageImporter 主 struct (主 file) — importURLs 产 ImportProgress 回调 + 返回 ImportResult
//    - ContentView / ImportView (Views/) — 接 ImportProgress 回调显示进度, 收 ImportResult 失败 toast
//    - ContentViewModel (Models/ViewModel/) — startImport() 返回 ImportResult
//    - SwiftData ModelContext — ImageImporter 持引用
//

import Foundation

// 导入进度信息
// V5.15: 加 inserted + failureCount 字段——UI 显示"X/Y · N 失败"更准确
//   inserted: 成功导入数（不含 unsupported format skip）
//   failureCount: 失败数（Phase 2 save 返回 Error 的 — V-8 P3 拆 2 阶段后从 importSingleImage 移到 Phase 2 save 步骤）
struct ImportProgress: Equatable, Sendable {
    var current: Int = 0
    var total: Int = 0
    var inserted: Int = 0
    var failureCount: Int = 0
    var isImporting: Bool = false
    var currentFilename: String? = nil

    /// V6.95.51 (P3 修): fraction 是真源, ContentView 改用 .fraction 读 (不再外部重算)
    /// V6.95.51 (P3 清理): 删 displayText + percentText 0 reader (V6.37.10 状态条改 inline 渲染, 不再调 .displayText)
    ///   displayText 之前是 V6.37.10 加的 helper — 之后被 status bar 改 inline, 字段成 dead code
    ///   percentText 注释说"保留向后兼容"但 V5.15 后 0 reader, 真不需要保留
    var fraction: Double {
        total > 0 ? Double(current) / Double(total) : 0
    }
}

struct ImportReport: Identifiable, Equatable, Sendable {
    enum Outcome: String, Sendable {
        case imported
        case skipped
        case failed
        case cancelled
    }

    struct Entry: Identifiable, Equatable, Sendable {
        let id: UUID
        let filename: String
        let outcome: Outcome
        let reason: String?

        init(filename: String, outcome: Outcome, reason: String? = nil) {
            id = UUID()
            self.filename = filename
            self.outcome = outcome
            self.reason = reason
        }
    }

    let id: UUID
    let startedAt: Date
    let finishedAt: Date
    let entries: [Entry]

    init(startedAt: Date, finishedAt: Date = Date(), entries: [Entry]) {
        id = UUID()
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.entries = entries
    }

    var importedCount: Int { entries.count { $0.outcome == .imported } }
    var skippedCount: Int { entries.count { $0.outcome == .skipped } }
    var failedCount: Int { entries.count { $0.outcome == .failed } }
}

/// V5.13: 导入结果——inserted 数 + 失败列表
/// - inserted: 成功导入数（含跳过的不支持格式——不算失败）
/// - failures: (URL, Error) 对——调用方接 toast
struct ImportResult: Sendable {
    let inserted: Int
    let failures: [(url: URL, error: Error)]
    let importedURLs: [URL]
    let skippedURLs: [URL]

    init(
        inserted: Int,
        failures: [(url: URL, error: Error)],
        importedURLs: [URL] = [],
        skippedURLs: [URL] = []
    ) {
        self.inserted = inserted
        self.failures = failures
        self.importedURLs = importedURLs
        self.skippedURLs = skippedURLs
    }

    var hasFailures: Bool { !failures.isEmpty }
    var failureCount: Int { failures.count }
}
