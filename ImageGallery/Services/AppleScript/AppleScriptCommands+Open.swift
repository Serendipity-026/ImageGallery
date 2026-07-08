//
//  AppleScriptCommands+Open.swift
//  ImageGallery
//
//  V6.138.1: 抽 OpenCommand → AppleScriptCommands+Open.swift
//    跟 V6.41 Copy+Core / V6.136.1 Copy+EmptyState 范式一致
//    抽 Command 1: OpenCommand (.sdef `open` command, L111-L161, 51 行)
//    AppleScript: tell application "ImageGallery" to open POSIX file "/x/y.jpg"
//    行为: 把文件 URL 通过 imagegallery:// URL scheme 重新路由
//    0 业务逻辑改动, 0 调用方变化 (AppleScript engine 通过 ObjC runtime 找 @objc(OpenCommand))
//
//  关联字段:
//    - NSScriptCommand (AppKit) — OpenCommand 父类
//    - imagegallery:// URL scheme handler (ImageGalleryApp) — ContentView 端消费
//    - AppleScriptErrorCode.parameterMissing (-1701) — 缺 directParameter 抛错
//

import os  // V6.169: Logger.app
import Foundation
import AppKit

// MARK: - Command 1: OpenCommand (.sdef `open` command)
//   AppleScript: tell application "ImageGallery" to open POSIX file "/x/y.jpg"
//   行为: 把文件 URL 通过 imagegallery:// URL scheme 重新路由
//   (V-7 P4 + V-7.5 已建好的 URL scheme handler 复用, 不重写 navigation 逻辑)
@objc(OpenCommand)
nonisolated final class OpenCommand: NSScriptCommand {
    private func _performMain() -> [URL] {
        // V6.95.53 (V-8 P4): 缺 directParameter → 抛 -1701 parameter missing
        //   跟 macOS Photos 真版 AppleScript 行为对齐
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

        // V6.95.53 (V-8 P4): 检查每个 URL 是否存在, 不存在 → -43 file not found
        //   Photos 真版 PhotosImport 同样行为: 文件不存在抛 -43
        for url in urls where !FileManager.default.fileExists(atPath: url.path) {
            Logger.app.error("V6.95.53: OpenCommand file not found: \(url.path, privacy: .public)")
            setScriptError(.fileNotFound, message: "File not found: \(url.path)")
            return []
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

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
