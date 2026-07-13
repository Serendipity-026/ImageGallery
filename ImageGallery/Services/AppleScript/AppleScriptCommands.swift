//
//  AppleScriptCommands.swift
//  ImageGallery
//
//  Shared AppleScript command infrastructure.
//
//  支持 7 个 commands: open / import / set rating / select / search / create folder / add tag.
//
//  桥接策略:
//    1. .sdef (ImageGallery.sdef) 定义 AppleScript 字典: 7 commands
//    2. NSScriptCommand 子类 (+Xxx file): performDefaultImplementation() 解析参数
//    3. NSScriptCommand 内部发 NotificationCenter 事件 / UserDefaults 桥接
//    4. ContentView 已有 handlers 接收, 调 model.grid.X() / model.importVM.X()
//
//  主 file 只保留共享基础设施：AppleScriptErrorCode enum、NSScriptCommand helper、
//  Notification.Name bridge。各 Command 业务类放在 +Xxx files。
//
//  关联字段:
//    - 7 Command 业务类 (Views/Services/AppleScriptCommands+{Open,Import,SetRating,Select,Search,CreateFolder,AddTag}.swift)
//    - AppleScriptErrorCode (主 file) — 7 Command 共享错误码
//    - NSScriptCommand extension (主 file) — setScriptError 桥接 helper
//    - Notification.Name extension (主 file) — 5 个 AppleScript 通知 (import / setRating / search / createFolder / addTag)
//    - ContentView 端 — 接收通知, 调 model.grid / model.importVM
//

import Foundation
import AppKit
import os

// MARK: - AppleScript 错误码
// 7 Command 共享 AppleScriptErrorCode enum。
// macOS 标准 Apple Event 错误码 (-43 / -1728 / -1701 / -1708 等) + 业务专属错误 (-100 / -101)
// AppleScript 端 try/catch 可拿到 number + string:
//   try
//     tell application "ImageGallery" to import POSIX file "/nonexistent.jpg"
//   on error errMsg number errNum
//     return "Error: " & errMsg & " (" & errNum & ")"
//   end try
//   → "Error: File not found (/nonexistent.jpg) (-43)"
//
// 跟 macOS Photos 真版 AppleScript 字典对齐:
//   Photos 真版 import file not found → -43 (FnfErr)
//   Photos 真版 photo/album not found → -1728 (ErrAEEventNotHandled)
//   Photos 真版 parameter missing → -1701 (ErrAEParamMissed)
enum AppleScriptErrorCode: Int {
    /// -43 file not found (FnfErr) — POSIX file 路径不存在
    case fileNotFound = -43
    /// -1728 can't get reference (ErrAEEventNotHandled) — photo / tag / folder 不存在
    case objectNotFound = -1728
    /// -1701 parameter missing (ErrAEParamMissed) — AppleScript directParameter 缺
    case parameterMissing = -1701
    /// -1708 general AE error (ErrAECantHandle) — 其他未分类错误
    case generalError = -1708
    /// -100 业务专属: 当前无 single selection (跟 Photos 真版 rating command 行为对齐)
    ///   Photos 真版 `set rating of photo 1 to 5` 当 photo 1 不存在 → -1728
    ///   我们的 `set rating` 不指定 photo, 直接对当前 single-selected 评分
    ///   失败场景: 0 张选中 / 多张选中 → -100
    case noSelection = -100
    /// -101 业务专属: rating 值越界 (0-5 之外)
    case ratingOutOfRange = -101
}

extension NSScriptCommand {
    /// 统一设置 AppleScript 错误码和错误消息。
    /// NSScriptCommand performDefaultImplementation 是 nonisolated override；
    /// AppKit 同步派发在 main thread，因此这里用 MainActor.assumeIsolated 包住
    /// scriptErrorNumber / scriptErrorString 赋值。
    nonisolated func setScriptError(_ code: AppleScriptErrorCode, message: String) {
        // ObjC NSScriptCommand scriptErrorNumber / scriptErrorString 是 @property,
        //   Swift 桥接为 var — 走 property assignment (不是 setScriptErrorNumber: method)
        // MainActor.assumeIsolated: 显式声明"我已在 main thread", 集中隔离 AppKit property 访问
        //   NSScriptCommand 由 AppKit 在 main thread 同步派发 (文档契约), 0 实际跨 actor 风险
        MainActor.assumeIsolated {
            // swift6-mode-scan: ignore nonisolated_mainactor_access MainActor.assumeIsolated 内 self.scriptErrorNumber, AppKit NSScriptCommand 契约保证 main thread 派发
            // access-scan: ignore nonisolated_calls_self MainActor.assumeIsolated 内 self access, AppKit NSScriptCommand 契约保证 main thread 派发
            self.scriptErrorNumber = code.rawValue
            // swift6-mode-scan: ignore nonisolated_mainactor_access 同上, self.scriptErrorString
            // access-scan: ignore nonisolated_calls_self 同上, MainActor.assumeIsolated 内 self access
            self.scriptErrorString = message
        }
    }
}

// MARK: - Notification.Name 扩展
extension Notification.Name {
    /// AppleScript import 通知 — userInfo["urls"]: [URL] (要 import 的文件 URL 列表)
    nonisolated static let appleScriptImportRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptImportRequested")

    /// AppleScript set rating 通知 — userInfo["rating"]: Int (0-5 星)
    nonisolated static let appleScriptSetRatingRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptSetRatingRequested")

    /// AppleScript search 通知 — userInfo["query"]: String
    nonisolated static let appleScriptSearchRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptSearchRequested")

    /// AppleScript create folder 通知 — userInfo["name"]: String
    nonisolated static let appleScriptCreateFolderRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptCreateFolderRequested")

    /// AppleScript add tag 通知 — userInfo["name"]: String
    nonisolated static let appleScriptAddTagRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptAddTagRequested")

}



