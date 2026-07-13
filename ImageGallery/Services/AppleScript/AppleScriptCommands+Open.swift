//
//  AppleScriptCommands+Open.swift
//  ImageGallery
//
//  AppleScript `open` command.
//  AppleScript: tell application "ImageGallery" to open POSIX file "/x/y.jpg"
//  行为: 把文件 URL 通过 imagegallery:// URL scheme 重新路由。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — OpenCommand 父类
//    - imagegallery:// URL scheme handler (ImageGalleryApp) — ContentView 端消费
//    - AppleScriptErrorCode.parameterMissing (-1701) — 缺 directParameter 抛错
//

import os
import Foundation
import AppKit

// MARK: - Command 1: OpenCommand (.sdef `open` command)
//   AppleScript: tell application "ImageGallery" to open POSIX file "/x/y.jpg"
//   行为: 把文件 URL 通过 imagegallery:// URL scheme 重新路由
@objc(OpenCommand)
nonisolated final class OpenCommand: NSScriptCommand {
    private func _performMain() -> [URL] {
        // 缺 directParameter → -1701 parameter missing。
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: OpenCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "open command requires a file path or list of files")
            return []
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

        // 检查每个 URL 是否存在，不存在 → -43 file not found。
        for url in urls where !FileManager.default.fileExists(atPath: url.path) {
            Logger.app.error("V6.95.53: OpenCommand file not found: \(url.path, privacy: .public)")
            setScriptError(.fileNotFound, message: "File not found: \(url.path)")
            return []
        }

        Logger.app.info("V6.95.53: OpenCommand urls=\(urls.count) 个")

        // 走现有 imagegallery:// URL scheme。
        // 简化: 第 1 个 URL 走 open handler (单 photo)
        if let firstURL = urls.first {
            let photoId = firstURL.absoluteString  // 用 URL 字符串当 id (查找时 match)
            UserDefaults.standard.set(photoId, forKey: "V6.95.53.pendingPhotoId")
            Logger.app.info("V6.95.53: OpenCommand set pendingPhotoId=\(photoId, privacy: .public)")
        }
        return urls
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
