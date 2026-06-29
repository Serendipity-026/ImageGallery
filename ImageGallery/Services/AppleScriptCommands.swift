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
import os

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
        // direct-parameter 解析: NSAppleEventManager 传 NSScriptCommand 直接参数
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: OpenCommand 缺 directParameter")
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
        guard let directParameter = directParameter else {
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
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: SetRatingCommand 缺 directParameter")
            return nil
        }
        // 解析 rating 整数 (0-5)
        let rating: Int
        if let int = directParameter as? Int {
            rating = int
        } else if let str = directParameter as? String, let int = Int(str) {
            rating = int
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            rating = descriptor.int32Value
        } else {
            Logger.app.error("V6.95.53: SetRatingCommand 无法解析 directParameter \(type(of: directParameter))")
            return nil
        }

        // 边界: 0-5 星
        let clampedRating = max(0, min(5, rating))
        Logger.app.info("V6.95.53: SetRatingCommand rating=\(clampedRating)")

        // 发通知给 ContentViewModel
        NotificationCenter.default.post(
            name: .appleScriptSetRatingRequested,
            object: nil,
            userInfo: ["rating": clampedRating]
        )
        return clampedRating
    }
}

// MARK: - Command 4: SelectCommand (.sdef `select` command)
//   AppleScript: tell application "ImageGallery" to select "UUID-string"
//   行为: 跟 V-7.5 URL scheme open?photoId=UUID 一样 (存 UserDefaults, onAppear 消费)
//   桥接: 复用 V-7.5 V6.95.53.pendingPhotoId key
@objc(SelectCommand)
final class SelectCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        guard let directParameter = directParameter,
              let photoId = directParameter as? String else {
            Logger.app.error("V6.95.53: SelectCommand 缺 directParameter 或不是 String")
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
        let query: String
        if let str = directParameter as? String {
            query = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            query = descriptor.stringValue ?? ""
        } else {
            query = ""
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
        let name: String
        if let str = directParameter as? String {
            name = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            name = descriptor.stringValue ?? ""
        } else {
            name = ""
        }

        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            Logger.app.error("V6.95.53: CreateFolderCommand name 为空")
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
        let name: String
        if let str = directParameter as? String {
            name = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            name = descriptor.stringValue ?? ""
        } else {
            name = ""
        }

        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            Logger.app.error("V6.95.53: AddTagCommand name 为空")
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
