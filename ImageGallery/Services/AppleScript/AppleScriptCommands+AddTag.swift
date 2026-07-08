//
//  AppleScriptCommands+AddTag.swift
//  ImageGallery
//
//  V6.138.7: 抽 AddTagCommand → AppleScriptCommands+AddTag.swift
//    抽 Command 7: AddTagCommand (.sdef `add tag` command, 42 行)
//    AppleScript: tell application "ImageGallery" to add tag "vacation" to photo 1
//    行为: 给当前选中的 photo 加 tag (tag 不存在则先建)
//    桥接: 发 .appleScriptAddTagRequested 通知, ContentView 接收 → model.grid.batchAddTag
//    ContentView 端不返回 photo 数 (NotificationCenter 是单向), AppleScript 端拿 0
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - NSScriptCommand (AppKit) — AddTagCommand 父类
//    - appleScriptAddTagRequested (Notification.Name, 主 file) — 桥接通知
//    - ContentViewModel / ContentView 端 — 接收通知加 tag
//

import os  // V6.169: Logger.app
import Foundation
import AppKit

// MARK: - Command 7: AddTagCommand (.sdef `add tag` command)
//   AppleScript: tell application "ImageGallery" to add tag "vacation" to photo 1
//   行为: 给当前选中的 photo 加 tag (tag 不存在则先建)
//   桥接: 发 .appleScriptAddTagRequested 通知, ContentView 接收 → model.grid.batchAddTag
@objc(AddTagCommand)
nonisolated final class AddTagCommand: NSScriptCommand {
    private func _performMain() -> Int {
        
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

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
