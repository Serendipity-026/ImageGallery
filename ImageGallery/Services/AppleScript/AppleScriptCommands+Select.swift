//
//  AppleScriptCommands+Select.swift
//  ImageGallery
//
//  AppleScript `select` command.
//  AppleScript: tell application "ImageGallery" to select "UUID-string"
//  行为: 写入 pending photo id，由 ContentView onAppear 消费。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — SelectCommand 父类
//    - UserDefaults pending photo bridge key
//    - ContentView.onAppear 端 — 消费 UserDefaults 选 photo
//

import os
import Foundation
import AppKit

// MARK: - Command 4: SelectCommand (.sdef `select` command)
//   AppleScript: tell application "ImageGallery" to select "UUID-string"
//   行为: 存 UserDefaults，ContentView.onAppear 消费
//   桥接: 复用 pending photo id key
@objc(SelectCommand)
nonisolated final class SelectCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // 缺 directParameter → -1701 parameter missing。
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: SelectCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "select command requires a photo ID (UUID)")
            return false
        }
        // directParameter 不是 String → -1708 general error。
        guard let photoId = directParameter as? String else {
            Logger.app.error("V6.95.53: SelectCommand directParameter 不是 String")
            setScriptError(.generalError, message: "select requires a string UUID, got \(type(of: directParameter))")
            return false
        }
        // UUID 格式非法 → -1728 object not found；这里提前给 AppleScript 端反馈。
        guard UUID(uuidString: photoId) != nil else {
            Logger.app.error("V6.95.53: SelectCommand photoId 不是合法 UUID: \(photoId, privacy: .public)")
            setScriptError(.objectNotFound, message: "Invalid UUID: \(photoId)")
            return false
        }

        Logger.app.info("V6.95.53: SelectCommand photoId=\(photoId, privacy: .public)")
        // 复用 pendingPhotoId key — ContentView.onAppear 自动消费。
        UserDefaults.standard.set(photoId, forKey: "V6.95.53.pendingPhotoId")
        return true
    }
}
