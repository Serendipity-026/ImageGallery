//
//  ContentViewModel+Selection.swift
//  ImageGallery
//
//  V6.118 (R-8 follow-up): 从 ContentViewModel.swift 抽 SidebarSelection 序列化 2 func 到独立 file
//   抽完后 ContentViewModel.swift 523 → ~395 行
//   跟 V6.28.1 GridViewModel+BatchOps / +BatchRename / +Operations 同 pattern:
//   extension 跟主 @MainActor @Observable class 同 module 可见, 0 改 access control
//   0 业务逻辑改动, 0 测试改动
//

import Foundation

extension ContentViewModel {
    /// 序列化 SidebarSelection
    func serializeSelection(_ selection: SidebarSelection?) -> String {
        guard let selection = selection else { return "all" }
        switch selection {
        case .all: return "all"
        case .unfiled: return "unfiled"
        case .duplicates: return "duplicates"
        case .recent7Days: return "recent7Days"
        case .largeFiles: return "largeFiles"
        case .albums: return "albums"
        case .tags: return "tags"
        // V6.08: UUID 字符串 (之前 .folder(Folder) 序列化为 f.id.uuidString)
        case .folder(let id): return "folder:\(id.uuidString)"
        case .tag(let id): return "tag:\(id.uuidString)"
        case .recentlyDeleted: return "recentlyDeleted"
        // P4.1: 智能文件夹 UUID 字符串 (跟 folder/tag 一样模式, "smartFolder:" 前缀)
        case .smartFolder(let id): return "smartFolder:\(id.uuidString)"
        // V6.201: @unknown default 兜底 — 未来 SidebarSelection 加新 case 走 .all
        @unknown default:           return "all"
        }
    }

    /// 恢复 SidebarSelection
    /// V6.14.7 设计: 保留 V3.6 lazy 策略 — restoreSelection 不查 DB (hot path, 启动期调, 每次 fetch IO 浪费)
    ///   orphan UUID (folder/tag/smartFolder 不存在) 仍返 .folder(uuid) / .tag(uuid) / .smartFolder(uuid)
    ///   真正 fallback 在 currentFolder / currentTag / currentSmartFolder (GridViewModel+Sidebar.swift)
    ///   fetch 失败 → nil → UI 走 .all
    /// V6.175.4 (撤回): 之前想加 fetchFirst 验证, 跟 V6.14.7 测试"orphan UUID 应原样返回"断言矛盾
    ///   改在 currentFolder 修 (V6.175.4.1 follow-up commit): orphan UUID 时改 sidebarSelection 兜底到 .all
    func restoreSelection(_ key: String) -> SidebarSelection? {
        guard modelContext != nil else { return nil }
        switch key {
        case "all": return .all
        case "unfiled": return .unfiled
        case "duplicates": return .duplicates
        case "recent7Days": return .recent7Days
        case "largeFiles": return .largeFiles
        case "albums": return .albums
        case "tags": return .tags
        case "recentlyDeleted": return .recentlyDeleted
        default:
            if key.hasPrefix("folder:") {
                let uuidStr = String(key.dropFirst(7))
                if let uuid = UUID(uuidString: uuidStr) {
                    // V6.08: 存 UUID 而非 @Model 引用——folder 不存在时 sidebarSelection 失效
                    return .folder(uuid)
                }
            }
            if key.hasPrefix("tag:") {
                let uuidStr = String(key.dropFirst(4))
                if let uuid = UUID(uuidString: uuidStr) {
                    return .tag(uuid)
                }
            }
            // P4.1: 智能文件夹恢复 (跟 folder/tag 同样 UUID 模式)
            if key.hasPrefix("smartFolder:") {
                let uuidStr = String(key.dropFirst(12))
                if let uuid = UUID(uuidString: uuidStr) {
                    return .smartFolder(uuid)
                }
            }
            return .all
        }
    }
}
