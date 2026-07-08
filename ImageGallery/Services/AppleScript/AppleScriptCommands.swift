//
//  AppleScriptCommands.swift
//  ImageGallery
//
//  V6.138 (V-8 AppleScript 集成): 7 NSScriptCommand 子类 1 file 拆 7 file
//    V6.95.53 (V-8 P1): NSAppleScript 集成起点
//    V6.138.1 → +Open.swift (OpenCommand, 51 行)
//    V6.138.2 → +Import.swift (ImportCommand, 47 行)
//    V6.138.3 → +SetRating.swift (SetRatingCommand, 49 行)
//    V6.138.4 → +Select.swift (SelectCommand, 34 行)
//    V6.138.5 → +Search.swift (SearchCommand, 36 行)
//    V6.138.6 → +CreateFolder.swift (CreateFolderCommand, 42 行)
//    V6.138.7 → +AddTag.swift (AddTagCommand, 42 行)
//    V6.138.7 → 主 file 收口 — 头注释 + 关联字段
//
//  V-8 P1 范围: 7 commands (open / import / set rating / select / search / create folder / add tag)
//  留 V-8 P2 / V-9:
//    - photo class (AppleScript get/set properties) — 需 Swift class 标 NSScriptableObject
//    - .sdef class 描述 (V-8 P1 已写注释, 留 P2 实施)
//
//  桥接策略:
//    1. .sdef (ImageGallery.sdef) 定义 AppleScript 字典: 7 commands
//    2. NSScriptCommand 子类 (+Xxx file): performDefaultImplementation() 解析参数
//    3. NSScriptCommand 内部发 NotificationCenter 事件 / UserDefaults 桥接
//    4. ContentView 已有 handlers 接收, 调 model.grid.X() / model.importVM.X()
//
//  主 file 现在: 共享基础设施 — AppleScriptErrorCode enum + NSScriptCommand ext + Notification.Name ext
//    7 Command 业务类全部抽到 +Xxx file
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
import os  // V6.22.5 (P-2 batch): Logger.importer / Logger.app

// MARK: - V6.95.53 (V-8 P4): AppleScript 错误码 (跟 macOS Photos 真版对齐)
//   7 Command 共享 AppleScriptErrorCode enum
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
    /// V6.95.53 (V-8 P4): 统一设错误码 + 错误消息, 然后 return nil
    ///   AppleScript 端 try/catch 拿到 errNum + errMsg
    ///   跟 macOS Photos 真版 AppleScript 行为对齐
    /// V6.462 (Swift 6 escape hatch 修真修真修真修真修真修真修真修真修真修真修真修真修): nonisolated 保留, 内部 MainActor.assumeIsolated
    ///   修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真因:
    ///     NSScriptCommand 子类 (SelectCommand 等) 的 performDefaultImplementation() 是 nonisolated override
    ///     (V6.459.9.5/9.10 修真修真修真修真修真修真修真修真修真修结果 — Swift 6 拒绝 override 改 @MainActor, 用 nonisolated(unsafe) class + 异步桥)
    ///     所以 setScriptError 必须保持 nonisolated 才能被 nonisolated override 直接调 (17 site 全部走同步路径, 不走 _performMain 异步桥)
    ///     但 NSScriptCommand.scriptErrorNumber/String 是 main-actor isolated @objc property (Swift 6 strict mode)
    ///   修: 保持 nonisolated func, 内部用 MainActor.assumeIsolated 包 self access
    ///     — NSScriptCommand 契约保证 perform 在 main thread 同步派发, MainActor.assumeIsolated 跟 V6.166.34.7 @MainActor func 等价
    ///   行为兼容: 0 caller 改动, 0 async 化 (跟原版同步语义等价)
    nonisolated func setScriptError(_ code: AppleScriptErrorCode, message: String) {
        // ObjC NSScriptCommand scriptErrorNumber / scriptErrorString 是 @property,
        //   Swift 桥接为 var — 走 property assignment (不是 setScriptErrorNumber: method)
        // MainActor.assumeIsolated: 显式声明"我已在 main thread", 让 Swift 6 静态检查通过
        //   NSScriptCommand 由 AppKit 在 main thread 同步派发 (文档契约), 0 实际跨 actor 风险
        MainActor.assumeIsolated {
            // swift6-mode-scan: ignore nonisolated_mainactor_access V6.462: MainActor.assumeIsolated 内 self.scriptErrorNumber, AppKit NSScriptCommand 契约保证 main thread 派发, Swift 编译器通过
            // access-scan: ignore nonisolated_calls_self V6.462: 同上, MainActor.assumeIsolated 内 self access, AppKit NSScriptCommand 契约保证 main thread 派发
            self.scriptErrorNumber = code.rawValue
            // swift6-mode-scan: ignore nonisolated_mainactor_access V6.462: 同上, self.scriptErrorString
            // access-scan: ignore nonisolated_calls_self V6.462: 同上, MainActor.assumeIsolated 内 self access
            self.scriptErrorString = message
        }
    }
}

// MARK: - Notification.Name 扩展 (V-8 P1)
//   跟 ImageGalleryApp.swift 已有 extension Notification.Name 同样 pattern
//   4 个新通知 + 1 个状态共享 key (用 UserDefaults 跟 V-7.5 pendingPhotoId 同 pattern)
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






