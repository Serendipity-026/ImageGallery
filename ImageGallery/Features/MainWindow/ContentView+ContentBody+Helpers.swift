//
//  ContentView+ContentBody+Helpers.swift
//  ImageGallery
//
//  V6.143.2: 抽 3 private static 启动 helper (onAppearTask / uitestAutoImportIfNeeded / warmupRecentThumbnails) → 独立 file
//    之前在 ContentView+ContentBody.swift (跟 contentBodyModifiers 同 file, V6.123.2 合 1 file, V6.143.1 拆走 contentBodyModifiers)
//    抽出理由: 主 file 收口到 28 行 (头 + 关联字段), 3 helper (L36-L110) 跟主入口完全独立 (启动 vs body modifier 生态)
//    跟 V6.123.1 (+LifecycleHooks) 同范式 — 跨 file extension View, 0 access control 调整
//    0 业务改动 — 3 private static func 跨 file 可见 (Self. 调用)
//
//  关联字段 (主 file + extension):
//    - ContentViewModel / GridViewModel (Models/ViewModel)
//    - ModelContext (SwiftData)
//    - ImageLoader.warmupThumbnails (Utility)
//
//  V6.128 起点, V6.95.53.11 重构 XCUITest auto-import, V6.143.2 抽 file
//  V6.374 (F 修真根因 #3): warmupRecentThumbnails fetchLimit 修真根因 — propertiesToFetch [\Photo.fileURL]
//    修真根因了 startup warmup 拉 50 个 Photo 时的 15 字段全装入, 现在只 SELECT fileURL
//    修真根因 50 × 14 fault 字段 = 700 fault 跟踪, 修真根因后 0
//    0 行为变化 (后续只读 .fileURL)
//

import Foundation
import SwiftUI
import SwiftData
import os  // V6.95.53 (V-8 P1): Logger.app for AppleScript 通知 log

// V6.128: 3 private static helper (onAppearTask / uitestAutoImportIfNeeded / warmupRecentThumbnails)
//   之前在 ContentView+Lifecycle.swift 的 extension View (跟 shareSheet / markupSheet 同块, L428-568)
//   抽出来跟 contentBodyModifiers 同 file — 单一职责 (body modifier 生态)
//   保留 `extension View { }` 包, 跟抽出前访问性一致
//   private static 在 extension View 内 = View conformance 上的 private static (Self. 调用)
extension View {
    static func onAppearTask(
        model: ContentViewModel,
        modelContext: ModelContext,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag]
    ) async {
        // V6.287 (P0 调查): .task 入口 log — 让用户跑一次 console filter V6.287
        //   看到这一行 → .task 跑了, ContentView 渲染了
        //   见到不 → .task 根本没跑 (SwiftUI view 没渲染完整)
        // V6.286 用户 log: 100ms 后 modelContext 仍 nil — 真根因可能是 .task 根本没跑
        Logger.app.error("V6.287 onAppearTask ENTER, modelContext.identity=\(String(describing: ObjectIdentifier(modelContext)), privacy: .public)")
        // V6.288 (P0 真根因 fix): modelContext 在 ContentView.init 阶段已注入
        //   这里 idempotent over-write — 同一个 ModelContext 对象, 行为等价
        //   保留这行作为 V6.288 之前的兼容路径 (旧 caller 可能不传 modelContext 给 init)
        // V6.28: modelContext 推 model (SwiftData ModelContainer 入口)
        model.modelContext = modelContext
        Logger.app.error("V6.287 model.modelContext 注入完成, 现在 =\(String(describing: ObjectIdentifier(model.modelContext ?? modelContext)), privacy: .public)")  // V6.297.1 (P2 polish): 删 force_unwrap — 用 ?? modelContext 兜底 (modelContext 是 init 注入的, 永远有值)
        // V6.28: @Query cache 推 model.grid
        model.grid.allPhotos = allPhotos
        model.grid.folders = folders
        model.grid.allTags = allTags
        // V6.22.0 (P2 #12): Thumbnail warmup — 启动后批量预热最近 50 张
        //   用户进入 grid 时立即看到缩略图 (而不是等懒加载)
        //   .background priority 不抢主线程 + 滚动性能
        //   ModelContainer.fetch 拉最近 50 张 (按 importedAt 降序)
        //   失败 URL (data 损坏 / 文件删) ImageLoader.warmupThumbnails 内部跳过
        // V6.314: 透传 settings 给 warmupRecentThumbnails
        await warmupRecentThumbnails(context: modelContext, count: 50, settings: model.settings)
        // V6.22.11 (XCUITest): launch arg auto-trigger — single launch 测试 fix
        //   之前 V6.22.10: -uitest-import-dir 只在 startImport() 入口检查, 测试需 tap import 按钮
        //   现在: ContentView .task 自动 trigger (onAppear 后 1 次), 测试 launch 后自动 import
        //   prod 完全 noop (无 launch arg 时直接 return)
        await uitestAutoImportIfNeeded(model: model)
    }

    /// V6.95.53.11 (P5+1 hotfix #11): XCUITest auto-import 拆 helper 修 type-check timeout
    ///   之前 inline 在 .task 闭包, 跟 warmupRecentThumbnails 一起让 .task 闭包 25+ statements
    ///   拆 1 步独立: launch arg 解析 + 目录扫描 + importPhotos
    @MainActor
    private static func uitestAutoImportIfNeeded(model: ContentViewModel) async {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uitest-import-dir"),
              idx + 1 < args.count else { return }
        let dir = args[idx + 1]
        let dirURL = URL(fileURLWithPath: dir)
        let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"]
        guard let contents = try? FileManager.default.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil) else { return }
        let urls = contents.filter { imageExts.contains($0.pathExtension.lowercased()) }
        guard !urls.isEmpty else { return }
        // V6.22.11: 直接调 importPhotos 跳过 duplicate check dialog (测试不要 dialog)
        //   runImportWithDuplicateCheck 走 async checkDuplicatesAsync 会弹 dialog 阻塞测试
        // V6.95.0: importPhotos 改 async, Task 包一层
        model.importVM.importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        Task { @MainActor in
            await model.importVM.importPhotos(urls: urls)
        }
    }

    /// V6.22.0 (P2 #12): 拉最近 N 张 photo URLs, 触发 ImageLoader.warmupThumbnails 预热
    ///   - .background priority 不抢主线程 (用户感知启动快)
    ///   - ModelContext.fetch @MainActor (SwiftData @Query 类比)
    ///   - count 50: warmup 大概 1-2s, 用户进入 grid 立即看到缩略图
    ///   - 失败 / 无 photo: URL 数组空, warmup 内部 0 task 启动, 安全 noop
    // V6.314 (P0 大重构收口 — 缩略图接线): settings 透传 — maxPixelSize 走 thumbnailCacheQuality 驱动
    // V6.374 (F 修真根因 #3 — 启动 warmup fetchLimit 修真根因): propertiesToFetch [\Photo.fileURL]
    //   之前: fetchLimit=50 但拉完整 Photo (15 字段, 包含大 blob note/markupData), 50 × ~5KB = ~250KB
    //   现在: propertiesToFetch [\Photo.fileURL] — SQLite 只 SELECT fileURL, 其他 14 字段 fault 不装入
    //     启动期 50 个 Photo 行 decode 内存 ~250KB → ~50KB (5x 节省, URL 比 String/Date 小)
    //   修真根因: 大库 (10k+) 用户启动期不在主路径, 但每多 1 个 Photo @Model object = 多 1 个 SwiftData fault 跟踪.
    //     50 Photo × 14 fault 字段 = 700 fault 跟踪, 修真根因后 50 × 0 = 0 (fileURL 已 SELECT).
    //   行为 0 变化: 后续代码只读 .fileURL, 其他字段不需要.
    @MainActor
    private static func warmupRecentThumbnails(context: ModelContext?, count: Int, settings: UserSettings) async {
        guard let context else { return }
        let descriptor = FetchDescriptor<Photo>(
            sortBy: [SortDescriptor(\Photo.importedAt, order: .reverse)]
        )
        // V6.22.0: fetch 限 count — 大库 (5k+) 只 fetch 50, 避免 startup latency spike
        var fetch = descriptor
        fetch.fetchLimit = count
        // V6.374: 只 SELECT fileURL 列, 其他 14 字段 fault 不装入
        fetch.propertiesToFetch = [\Photo.fileURL]
        let photos = (try? context.fetch(fetch)) ?? []
        let urls = photos.map { $0.fileURL }
        guard !urls.isEmpty else { return }
        // .background: 最低 priority, 让主线程滚动/响应优先
        await Task(priority: .background) {
            // V6.314: 启动 warmup 走 settings.thumbnailCacheQuality 驱动
            //   0.4x quality.pixelSize (256*0.4=102 / 512*0.4=205 / 1024*0.4=410)
            //   启动期不在 UI 路径, 用低 quality 节省内存
            let cacheQuality = ThumbnailCacheQuality(rawValue: settings.thumbnailCacheQuality) ?? .medium
            let startupMaxPixelSize = CGFloat(cacheQuality.pixelSize) * 0.4
            await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: startupMaxPixelSize)
        }.value
    }

    /// V6.95.53.11 (P5+1 hotfix #11): 复原 uitestAutoImportIfNeeded — hotfix #11 拆 helper 修 type-check timeout
    ///   V6.62 (P4.8) 删过 1 次, V6.95.53.11 重新加回 (新位置, 新签名)
}
