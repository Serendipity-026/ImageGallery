//
//  AppleScriptCommands+Import.swift
//  ImageGallery
//
//  V6.138.2: 抽 ImportCommand → AppleScriptCommands+Import.swift
//    抽 Command 2: ImportCommand (.sdef `import` command, 47 行)
//    AppleScript: tell application "ImageGallery" to import POSIX file "/x/y.jpg"
//    行为: 调 ContentViewModel.startImport 实际复制文件到 PhotoStorage
//    桥接: 发 appleScriptImportRequested 通知, ContentView 接收
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - NSScriptCommand (AppKit) — ImportCommand 父类
//    - appleScriptImportRequested (Notification.Name, 主 file) — 桥接通知
//    - ContentViewModel.startImport / ContentView 端 — 接收通知
//

import os  // V6.169: Logger.app
import Foundation
import AppKit

// MARK: - Command 2: ImportCommand (.sdef `import` command)
//   AppleScript: tell application "ImageGallery" to import POSIX file "/x/y.jpg"
//   行为: 调 ContentViewModel.startImport 实际复制文件到 PhotoStorage
//   桥接: 发 appleScriptImportRequested 通知, ContentView 接收
@objc(ImportCommand)
nonisolated final class ImportCommand: NSScriptCommand {
    private func _performMain() -> Int {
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

        // AppleScript is an external entry point, so it still bridges through NotificationCenter.
        NotificationCenter.default.post(
            name: .appleScriptImportRequested,
            object: nil,
            userInfo: ["urls": urls]
        )
        return urls.count
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
