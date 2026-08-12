//
//  AppleScriptCommands+Import.swift
//  ImageGallery
//
//  AppleScript `import` command.
//  AppleScript: tell application "ImageGallery" to import POSIX file "/x/y.jpg"
//  行为: 调 ContentViewModel.startImport 实际复制文件到 PhotoStorage。
//  桥接: ExternalCommandBridge.importFiles。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — ImportCommand 父类
//    - ExternalCommandBridge — 类型化跨框架请求
//    - ContentViewModel.handleExternalCommand — 主窗口路由
//

import os
import Foundation
import AppKit

@objc(ImportCommand)
nonisolated final class ImportCommand: NSScriptCommand {
    private func _performMain() -> Int {
        // 缺 directParameter → -1701 parameter missing。
        guard let directParameter = directParameter else {
            Logger.app.error("ImportCommand 缺 directParameter")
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

        // 检查每个 URL 是否存在，不存在 → -43 file not found。
        for url in urls where !FileManager.default.fileExists(atPath: url.path) {
            Logger.app.error("ImportCommand file not found: \(url.path, privacy: .private)")
            setScriptError(.fileNotFound, message: "File not found: \(url.path)")
            return 0
        }

        Logger.app.info("ImportCommand urls=\(urls.count) 个")

        ExternalCommandBridge.post(.importFiles(urls))
        return urls.count
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
