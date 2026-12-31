//
//  AppleScriptCommands+AddTag.swift
//  ImageGallery
//
//  AppleScript `add tag` command.
//  AppleScript: tell application "ImageGallery" to add tag "vacation" to photo 1
//  行为: 给当前选中的 photo 加 tag (tag 不存在则先建)。
//  桥接: ExternalCommandBridge.addTag。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — AddTagCommand 父类
//    - ExternalCommandBridge — 类型化跨框架请求
//    - ContentViewModel.handleExternalCommand — 主窗口路由
//

import os
import Foundation
import AppKit

@objc(AddTagCommand)
nonisolated final class AddTagCommand: NSScriptCommand {
    private func _performMain() -> Int {
        
        // nil → -1701；类型不对 → -1708。
        let name: String
        switch AppleScriptParameters.text(directParameter) {
        case .missing:
            Logger.app.error("AddTagCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "add tag command requires a tag name")
            return 0
        case .wrongType(let actualType):
            Logger.app.error("AddTagCommand directParameter 无法解析 \(actualType)")
            setScriptError(.generalError, message: "add tag requires a text string, got \(actualType)")
            return 0
        case .value(let value):
            name = value
        }
        
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // trim 后空 → -1701。
            Logger.app.error("AddTagCommand name 为空")
            setScriptError(.parameterMissing, message: "Tag name cannot be empty or whitespace")
            return 0
        }
        
        Logger.app.info("AddTagCommand name=\(trimmed, privacy: .private)")
        ExternalCommandBridge.post(.addTag(trimmed))
        return 0  // ContentView 端不返回 photo 数，AppleScript 端拿 0。
            
        
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
