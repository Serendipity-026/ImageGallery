//
//  SecurityScopedBookmark.swift
//  ImageGallery
//
//  V6.95.2 (audit C24): Security-scoped bookmark 封装
//
//  背景:
//    V6.39.1 引入 defaultImportLocation 存 file:// 绝对路径 — V6.95.0 沙盒化前可工作
//    V6.95.0 sandbox + bookmarks.app-scope entitlement 已就位, 但还没真正使用
//    沙盒下, 容器路径跨 launch 会变 (~/Library/Containers/<bundle>/Data/...),
//      绝对路径访问会失败, 必须用 security-scoped bookmark
//
//  设计:
//    - 纯静态 API, 不持有状态 (per call 解析)
//    - create(url:): 把 URL 包装成 .withSecurityScope bookmark data
//    - resolve(data:): 把 data 反解成 URL, 标记 isStale 触发 re-create
//    - withAccess(_:_:): start/stop 配对封装, body 内可安全访问
//    - 4 种错误分类: .noPermission / .stale / .invalidData / .unknown
//    - 全部标 @MainActor (跟 UserSettings / ImportViewModel 一致, SwiftData 也 MainActor)
//
//  测试 seam (V6.95.2):
//    - SecurityScopedBookmarkError: Equatable, 测试可断言
//    - resolve/create 是纯函数, 测试不需要沙盒 — 可用普通 URL 创建 bookmark 在非沙盒环境跑
//

import Foundation
import os

/// V6.95.2 (audit C24): bookmark 操作错误分类
/// Equatable 便于测试断言
enum SecurityScopedBookmarkError: Error, Equatable {
    /// 用户拒绝授权 / TCC 拒绝
    case noPermission
    /// bookmark data 损坏或格式不兼容
    case invalidData
    /// bookmark 还能 resolve 但 URL 已变 (用户移走文件夹) — 需要清掉让用户重选
    case stale(URL)
    /// 其他 OS 错误 (磁盘满 / 权限全拒)
    case unknown(String)
}

/// V6.95.2 (audit C24): security-scoped bookmark 封装层
@MainActor
enum SecurityScopedBookmark {
    /// V6.95.2: 把用户选定的 folder URL 包装成 .withSecurityScope bookmark data
    ///   调用方应保证 url 来自 NSOpenPanel / .fileImporter (已 user-selected entitlement 通过)
    ///   非用户选的 URL (例如程序拼出来的) 会抛 .noPermission
    static func create(url: URL) throws -> Data {
        do {
            return try url.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
        } catch let nsErr as NSError {
            Logger.app.error("V6.95.2 bookmark create failed for \(url.path, privacy: .public): \(nsErr.domain) \(nsErr.code)")
            // NSCocoaErrorDomain 257 = NSFileReadNoPermissionError
            if nsErr.domain == NSCocoaErrorDomain && nsErr.code == 257 {
                throw SecurityScopedBookmarkError.noPermission
            }
            throw SecurityScopedBookmarkError.unknown("\(nsErr.domain).\(nsErr.code)")
        }
    }

    /// V6.95.2: 把 bookmark data 反解成 URL
    ///   返回值是 (URL, isStale) 元组 — isStale=true 表示文件被移走, 调用方应清掉旧 bookmark
    ///   isStale 但 URL 仍可用时由调用方决定是否继续 (例如显示原路径给用户看)
    ///   真正的 stale 处理在 withAccess 中体现 (会 stop accessing + 抛 .stale)
    static func resolve(data: Data) throws -> (url: URL, isStale: Bool) {
        var isStale = false
        do {
            let url = try URL(
                resolvingBookmarkData: data,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            return (url, isStale)
        } catch let nsErr as NSError {
            Logger.app.error("V6.95.2 bookmark resolve failed: \(nsErr.domain) \(nsErr.code)")
            // V6.166.16 (P0 fix): 加 NSFileNoSuchFileError (code=4) → .stale
            //   之前 (bug): sandboxed test 删文件后 resolve 报 code 4 → 走 .invalidData
            //   但语义上"文件不在了"= stale (用户移走/删了 bookmark 指向的资源)
            //   修法: 优先判 code 4 → 抛 .stale (跟 isStale=true 路径等价)
            //   兜底: 257 (no permission) → .noPermission
            //   其他 → .invalidData
            if nsErr.domain == NSCocoaErrorDomain && nsErr.code == 4 {
                // NSCocoaErrorDomain 4 = NSFileNoSuchFileError
                // 文件被删, 没法返 URL (resource 不存在), 抛 .stale 让 caller 清掉旧 bookmark
                throw SecurityScopedBookmarkError.stale(URL(fileURLWithPath: "/"))
            }
            if nsErr.domain == NSCocoaErrorDomain && (nsErr.code == 257 || nsErr.code == 260) {
                // 257 = no permission, 260 = NSFileReadUnknownStringEncodingError / 类似损坏
                throw SecurityScopedBookmarkError.noPermission
            }
            throw SecurityScopedBookmarkError.invalidData
        }
    }

    /// V6.95.2: 配对封装 start/stop + stale 处理
    ///   body 返回的 T 透传给调用方; body 抛错时也保证 stop (defer)
    ///   典型用法:
    ///     let urls = try SecurityScopedBookmark.withAccess(settings.importLocationBookmark!) { url in
    ///         try collectImageURLs(in: url)
    ///     }
    static func withAccess<T>(
        _ data: Data,
        _ body: (URL) throws -> T
    ) throws -> T {
        let (url, isStale) = try resolve(data: data)
        // V6.95.2: 沙盒下访问前必须显式 start; 用 defer 保证 stop 配对
        let didStart = url.startAccessingSecurityScopedResource()
        defer {
            if didStart {
                url.stopAccessingSecurityScopedResource()
            }
        }
        if isStale {
            // V6.95.2: 文件被移走 — 不进入 body, 让调用方清掉 + 提示用户重选
            throw SecurityScopedBookmarkError.stale(url)
        }
        return try body(url)
    }
}
