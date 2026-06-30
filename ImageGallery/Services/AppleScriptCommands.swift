//
//  AppleScriptCommands.swift
//  ImageGallery
//
//  V6.95.53 (V-8 P1): NSAppleScript 集成 — 4 NSScriptCommand 子类
//
//  V-8 P1 范围: 4 commands (open / import / set rating / select)
//  留 V-8 P2 / V-9:
//    - photo class (AppleScript get/set properties) — 需 Swift class 标 NSScriptableObject
//    - search / createFolder / addTag commands
//    - .sdef class 描述 (V-8 P1 已写注释, 留 P2 实施)
//
//  桥接策略:
//    1. .sdef (ImageGallery.sdef) 定义 AppleScript 字典: 4 commands
//    2. NSScriptCommand 子类 (本文件): performDefaultImplementation() 解析参数
//    3. NSScriptCommand 内部发 NotificationCenter 事件 (import / set rating)
//       或直接 setUserDefaults (open / select 复用 V-7 + V-7.5 URL scheme 路径)
//    4. ContentView 已有 handlers 接收通知, 调 model.grid.X() / model.importVM.X()
//    5. 返回 AppleScript value 给调用方 (osascript 看返回值)
//
//  为什么不走 NSDocumentController:
//    - ImageGallery 不是 document-based app (没有 File > New / File > Open 走 NSDocument 的范式)
//    - 加 NSDocumentController 子类违反 macOS HIG
//    - 走 NotificationCenter 桥接是 macOS 标准的 "NSApplication 自定义命令" 模式
//
//  注册方式:
//    - .sdef 编译时由 Xcode 自动 codegen Application class (AppleScriptObjC bridge)
//    - 我们只需声明 NSScriptCommand 子类, 系统根据 .sdef 中的 command code 路由
//    - e.g. .sdef 里 `import` command code="ImageImport" → 系统找 NSClassFromString("ImageImport") 子类
//
//  使用例 (osascript):
//    tell application "ImageGallery"
//        import POSIX file "/Users/x/Pictures/photo.jpg"
//    end tell
//
//  错误处理:
//    - 文件不存在 / 不是 image → throw NSAppleScript.errorNumber (e.g. -1728 for file not found)
//    - 找不到 photo / 当前无选中 → return false / 抛 error
//

import Foundation
import AppKit
import os  // V6.22.5 (P-2 batch): Logger.importer / Logger.app

// MARK: - V6.95.53 (V-8 P4): AppleScript 错误码 (跟 macOS Photos 真版对齐)
//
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
    func setScriptError(_ code: AppleScriptErrorCode, message: String) {
        // ObjC NSScriptCommand scriptErrorNumber / scriptErrorString 是 @property,
        //   Swift 桥接为 var — 走 property assignment (不是 setScriptErrorNumber: method)
        self.scriptErrorNumber = code.rawValue
        self.scriptErrorString = message
    }
}

// MARK: - Notification.Name 扩展 (V-8 P1)
//   跟 ImageGalleryApp.swift 已有 extension Notification.Name 同样 pattern
//   4 个新通知 + 1 个状态共享 key (用 UserDefaults 跟 V-7.5 pendingPhotoId 同 pattern)
extension Notification.Name {
    /// AppleScript import 通知 — userInfo["urls"]: [URL] (要 import 的文件 URL 列表)
    static let appleScriptImportRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptImportRequested")

    /// AppleScript set rating 通知 — userInfo["rating"]: Int (0-5 星)
    static let appleScriptSetRatingRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptSetRatingRequested")

    /// AppleScript search 通知 — userInfo["query"]: String
    static let appleScriptSearchRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptSearchRequested")

    /// AppleScript create folder 通知 — userInfo["name"]: String
    static let appleScriptCreateFolderRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptCreateFolderRequested")

    /// AppleScript add tag 通知 — userInfo["name"]: String
    static let appleScriptAddTagRequested = Notification.Name("com.iridescent.ImageGallery.appleScriptAddTagRequested")

}

// MARK: - Command 1: OpenCommand (.sdef `open` command)
//   AppleScript: tell application "ImageGallery" to open POSIX file "/x/y.jpg"
//   行为: 把文件 URL 通过 imagegallery:// URL scheme 重新路由
//   (V-7 P4 + V-7.5 已建好的 URL scheme handler 复用, 不重写 navigation 逻辑)
@objc(OpenCommand)
final class OpenCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): 缺 directParameter → 抛 -1701 parameter missing
        //   跟 macOS Photos 真版 AppleScript 行为对齐
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: OpenCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "open command requires a file path or list of files")
            return nil
        }
        // 解析 file URL (可能是单 file 或 list of files)
        let urls: [URL] = {
            if let url = directParameter as? URL {
                return [url]
            } else if let path = directParameter as? String {
                return [URL(fileURLWithPath: path)]
            } else if let descriptor = directParameter as? NSAppleEventDescriptor {
                // NSAppleEventDescriptor 解析 list of files
                return descriptor.coerce(toDescriptorType: typeAEList).flatMap { list in
                    (0..<list.numberOfItems).compactMap { i in
                        list.atIndex(i + 1)?.stringValue.flatMap { URL(fileURLWithPath: $0) }
                    }
                } ?? []
            }
            return []
        }()

        // V6.95.53 (V-8 P4): 检查每个 URL 是否存在, 不存在 → -43 file not found
        //   Photos 真版 PhotosImport 同样行为: 文件不存在抛 -43
        for url in urls where !FileManager.default.fileExists(atPath: url.path) {
            Logger.app.error("V6.95.53: OpenCommand file not found: \(url.path, privacy: .public)")
            setScriptError(.fileNotFound, message: "File not found: \(url.path)")
            return nil
        }

        Logger.app.info("V6.95.53: OpenCommand urls=\(urls.count) 个")

        // 走现有 imagegallery:// URL scheme (V-7 P4 handler 复用)
        // 简化: 第 1 个 URL 走 open handler (单 photo)
        if let firstURL = urls.first {
            let photoId = firstURL.absoluteString  // 用 URL 字符串当 id (查找时 match)
            UserDefaults.standard.set(photoId, forKey: "V6.95.53.pendingPhotoId")
            Logger.app.info("V6.95.53: OpenCommand set pendingPhotoId=\(photoId, privacy: .public)")
        }
        return urls
    }
}

// MARK: - Command 2: ImportCommand (.sdef `import` command)
//   AppleScript: tell application "ImageGallery" to import POSIX file "/x/y.jpg"
//   行为: 调 ContentViewModel.startImport 实际复制文件到 PhotoStorage
//   桥接: 发 appleScriptImportRequested 通知, ContentView 接收
@objc(ImportCommand)
final class ImportCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): 缺 directParameter → -1701 parameter missing
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: ImportCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "import command requires a file path or list of files")
            return 0
        }
        // 解析 file URL list (跟 OpenCommand 同样 pattern)
        let urls: [URL] = {
            if let url = directParameter as? URL {
                return [url]
            } else if let path = directParameter as? String {
                return [URL(fileURLWithPath: path)]
            } else if let descriptor = directParameter as? NSAppleEventDescriptor {
                return descriptor.coerce(toDescriptorType: typeAEList).flatMap { list in
                    (0..<list.numberOfItems).compactMap { i in
                        list.atIndex(i + 1)?.stringValue.flatMap { URL(fileURLWithPath: $0) }
                    }
                } ?? []
            }
            return []
        }()

        // V6.95.53 (V-8 P4): 检查每个 URL 是否存在, 不存在 → -43 file not found
        //   跟 OpenCommand 同 pattern
        for url in urls where !FileManager.default.fileExists(atPath: url.path) {
            Logger.app.error("V6.95.53: ImportCommand file not found: \(url.path, privacy: .public)")
            setScriptError(.fileNotFound, message: "File not found: \(url.path)")
            return 0
        }

        Logger.app.info("V6.95.53: ImportCommand urls=\(urls.count) 个")

        // 发通知给 ContentView / ContentViewModel (跟 .newFolderRequested 同 pattern)
        NotificationCenter.default.post(
            name: .appleScriptImportRequested,
            object: nil,
            userInfo: ["urls": urls]
        )
        return urls.count
    }
}

// MARK: - Command 3: SetRatingCommand (.sdef `set rating` command)
//   AppleScript: tell application "ImageGallery" to set rating of photo 1 to 5
//   行为: 对当前单选 photo 调 ContentViewModel 评分
//   桥接: 发 appleScriptSetRatingRequested 通知, ContentView 接收
//   限制: 需要有 1 张单选 photo (跟 V-7.5 consumePendingPhotoId 同 selection 真相源)
@objc(SetRatingCommand)
final class SetRatingCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): 缺 directParameter → -1701 parameter missing
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: SetRatingCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "set rating command requires a rating value (0-5)")
            return nil
        }
        // 解析 rating 整数 (0-5)
        let rating: Int
        if let int = directParameter as? Int {
            rating = int
        } else if let str = directParameter as? String, let int = Int(str) {
            rating = int
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            rating = Int(descriptor.int32Value)
        } else {
            // V6.95.53 (V-8 P4): 无法解析 (非 int / string / descriptor) → -1708 general error
            Logger.app.error("V6.95.53: SetRatingCommand 无法解析 directParameter \(type(of: directParameter))")
            setScriptError(.generalError, message: "set rating requires an integer value, got \(type(of: directParameter))")
            return nil
        }

        // V6.95.53 (V-8 P4): rating 越界 → -101 rating out of range
        //   .sdef 暴露 0-5, 越界应抛 error (跟 Photos 真版 PhotosSetRating 行为对齐)
        //   之前 (V-8 P1): max(0, min(5, rating)) 静默 clamp — AppleScript 端不知道值被改了
        guard rating >= 0 && rating <= 5 else {
            Logger.app.error("V6.95.53: SetRatingCommand rating \(rating) 越界 (0-5)")
            setScriptError(.ratingOutOfRange, message: "Rating must be 0-5, got \(rating)")
            return nil
        }

        Logger.app.info("V6.95.53: SetRatingCommand rating=\(rating)")

        // 发通知给 ContentViewModel
        NotificationCenter.default.post(
            name: .appleScriptSetRatingRequested,
            object: nil,
            userInfo: ["rating": rating]
        )
        return rating
    }
}

// MARK: - Command 4: SelectCommand (.sdef `select` command)
//   AppleScript: tell application "ImageGallery" to select "UUID-string"
//   行为: 跟 V-7.5 URL scheme open?photoId=UUID 一样 (存 UserDefaults, onAppear 消费)
//   桥接: 复用 V-7.5 V6.95.53.pendingPhotoId key
@objc(SelectCommand)
final class SelectCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): 缺 directParameter → -1701 parameter missing
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: SelectCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "select command requires a photo ID (UUID)")
            return false
        }
        // V6.95.53 (V-8 P4): directParameter 不是 String → -1708 general error
        guard let photoId = directParameter as? String else {
            Logger.app.error("V6.95.53: SelectCommand directParameter 不是 String")
            setScriptError(.generalError, message: "select requires a string UUID, got \(type(of: directParameter))")
            return false
        }
        // V6.95.53 (V-8 P4): UUID 格式非法 → -1728 object not found
        //   注意: ContentView.onAppear consumePendingPhotoId 也会 reject 非法 UUID (V-7.5)
        //   这里提前 reject 给 AppleScript 端早反馈
        guard UUID(uuidString: photoId) != nil else {
            Logger.app.error("V6.95.53: SelectCommand photoId 不是合法 UUID: \(photoId, privacy: .public)")
            setScriptError(.objectNotFound, message: "Invalid UUID: \(photoId)")
            return false
        }

        Logger.app.info("V6.95.53: SelectCommand photoId=\(photoId, privacy: .public)")
        // 复用 V-7.5 pendingPhotoId key — ContentView.onAppear 自动消费
        UserDefaults.standard.set(photoId, forKey: "V6.95.53.pendingPhotoId")
        return true
    }
}

// MARK: - Command 5: SearchCommand (.sdef `search` command)
//   AppleScript: tell application "ImageGallery" to search "beach"
//   行为: 设置 sidebar 搜索词 (model.grid.searchText)
//   桥接: 发 .appleScriptSearchRequested 通知, ContentView 接收
@objc(SearchCommand)
final class SearchCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): search 接受空 string (clear search) 但不能 nil
        //   directParameter = nil 在 osascript 端对应 'search' 无参数 — 抛 -1701
        //   跟 set rating 不同: search 允许空 string 当 "clear" 语义
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: SearchCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "search command requires a query string (empty to clear)")
            return ""
        }
        let query: String
        if let str = directParameter as? String {
            query = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            query = descriptor.stringValue ?? ""
        } else {
            // V6.95.53 (V-8 P4): 类型不对 → -1708 general error
            Logger.app.error("V6.95.53: SearchCommand directParameter 无法解析 \(type(of: directParameter))")
            setScriptError(.generalError, message: "search requires a text string, got \(type(of: directParameter))")
            return ""
        }

        Logger.app.info("V6.95.53: SearchCommand query=\(query, privacy: .public)")
        NotificationCenter.default.post(
            name: .appleScriptSearchRequested,
            object: nil,
            userInfo: ["query": query]
        )
        return query
    }
}

// MARK: - Command 6: CreateFolderCommand (.sdef `create folder` command)
//   AppleScript: tell application "ImageGallery" to create folder "Vacation 2026"
//   行为: 跳过 alert 交互, 直接用传入 name 建 folder
//   桥接: 发 .appleScriptCreateFolderRequested 通知, ContentView 接收 → model.createFolderFromName
@objc(CreateFolderCommand)
final class CreateFolderCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): directParameter = nil → -1701
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: CreateFolderCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "create folder command requires a folder name")
            return ""
        }
        let name: String
        if let str = directParameter as? String {
            name = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            name = descriptor.stringValue ?? ""
        } else {
            // V6.95.53 (V-8 P4): 类型不对 → -1708
            Logger.app.error("V6.95.53: CreateFolderCommand directParameter 无法解析 \(type(of: directParameter))")
            setScriptError(.generalError, message: "create folder requires a text string, got \(type(of: directParameter))")
            return ""
        }

        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // V6.95.53 (V-8 P4): trim 后空 → -1701 (跟 nil 同样视为缺有效值)
            Logger.app.error("V6.95.53: CreateFolderCommand name 为空")
            setScriptError(.parameterMissing, message: "Folder name cannot be empty or whitespace")
            return ""
        }

        Logger.app.info("V6.95.53: CreateFolderCommand name=\(trimmed, privacy: .public)")
        NotificationCenter.default.post(
            name: .appleScriptCreateFolderRequested,
            object: nil,
            userInfo: ["name": trimmed]
        )
        return trimmed
    }
}

// MARK: - Command 7: AddTagCommand (.sdef `add tag` command)
//   AppleScript: tell application "ImageGallery" to add tag "vacation" to photo 1
//   行为: 给当前选中的 photo 加 tag (tag 不存在则先建)
//   桥接: 发 .appleScriptAddTagRequested 通知, ContentView 接收 → model.grid.batchAddTag
@objc(AddTagCommand)
final class AddTagCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): nil → -1701
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: AddTagCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "add tag command requires a tag name")
            return 0
        }
        let name: String
        if let str = directParameter as? String {
            name = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            name = descriptor.stringValue ?? ""
        } else {
            // V6.95.53 (V-8 P4): 类型不对 → -1708
            Logger.app.error("V6.95.53: AddTagCommand directParameter 无法解析 \(type(of: directParameter))")
            setScriptError(.generalError, message: "add tag requires a text string, got \(type(of: directParameter))")
            return 0
        }

        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // V6.95.53 (V-8 P4): trim 后空 → -1701
            Logger.app.error("V6.95.53: AddTagCommand name 为空")
            setScriptError(.parameterMissing, message: "Tag name cannot be empty or whitespace")
            return 0
        }

        Logger.app.info("V6.95.53: AddTagCommand name=\(trimmed, privacy: .public)")
        NotificationCenter.default.post(
            name: .appleScriptAddTagRequested,
            object: nil,
            userInfo: ["name": trimmed]
        )
        return 0  // ContentView 端不返回 photo 数 (NotificationCenter 是单向), AppleScript 端拿 0
    }
}
