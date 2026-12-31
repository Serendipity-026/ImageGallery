//
//  AppleScriptCommands+CreateFolder.swift
//  ImageGallery
//
//  AppleScript `create folder` command.
//  AppleScript: tell application "ImageGallery" to create folder "Vacation 2026"
//  行为: 跳过 alert 交互，直接用传入 name 建 folder。
//  桥接: ExternalCommandBridge.createFolder。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — CreateFolderCommand 父类
//    - ExternalCommandBridge — 类型化跨框架请求
//    - ContentViewModel.handleExternalCommand — 主窗口路由
//

import os
import Foundation
import AppKit

@objc(CreateFolderCommand)
nonisolated final class CreateFolderCommand: NSScriptCommand {
    private func _performMain() -> Int {
        
        // directParameter = nil → -1701；类型不对 → -1708。
        let name: String
        switch AppleScriptParameters.text(directParameter) {
        case .missing:
            Logger.app.error("CreateFolderCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "create folder command requires a folder name")
            return 0
        case .wrongType(let actualType):
            Logger.app.error("CreateFolderCommand directParameter 无法解析 \(actualType)")
            setScriptError(.generalError, message: "create folder requires a text string, got \(actualType)")
            return 0
        case .value(let value):
            name = value
        }
        
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // trim 后空 → -1701。
            Logger.app.error("CreateFolderCommand name 为空")
            setScriptError(.parameterMissing, message: "Folder name cannot be empty or whitespace")
            return 0
        }
        
        Logger.app.info("CreateFolderCommand name=\(trimmed, privacy: .private)")
        ExternalCommandBridge.post(.createFolder(trimmed))
        // ContentView 端不返回 folder name；AppleScript 端拿 0 作为同步完成信号。
        return 0
            
        
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
