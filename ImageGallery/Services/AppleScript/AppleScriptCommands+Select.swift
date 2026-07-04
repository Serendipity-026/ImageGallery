//
//  AppleScriptCommands+Select.swift
//  ImageGallery
//
//  V6.138.4: 抽 SelectCommand → AppleScriptCommands+Select.swift
//    抽 Command 4: SelectCommand (.sdef `select` command, 34 行)
//    AppleScript: tell application "ImageGallery" to select "UUID-string"
//    行为: 跟 V-7.5 URL scheme open?photoId=UUID 一样 (存 UserDefaults, onAppear 消费)
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - NSScriptCommand (AppKit) — SelectCommand 父类
//    - UserDefaults "V6.95.53.pendingPhotoId" — 桥接 key
//    - ContentView.onAppear 端 — 消费 UserDefaults 选 photo
//

import os  // V6.169: Logger.app
import Foundation
import AppKit

// MARK: - Command 4: SelectCommand (.sdef `select` command)
//   AppleScript: tell application "ImageGallery" to select "UUID-string"
//   行为: 跟 V-7.5 URL scheme open?photoId=UUID 一样 (存 UserDefaults, onAppear 消费)
//   桥接: 复用 V-7.5 V6.95.53.pendingPhotoId key
@objc(SelectCommand)
nonisolated final class SelectCommand: NSScriptCommand {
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
