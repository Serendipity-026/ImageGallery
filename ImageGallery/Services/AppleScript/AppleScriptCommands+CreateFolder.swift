//
//  AppleScriptCommands+CreateFolder.swift
//  ImageGallery
//
//  AppleScript `create folder` command.
//  AppleScript: tell application "ImageGallery" to create folder "Vacation 2026"
//  行为: 跳过 alert 交互，直接用传入 name 建 folder。
//  桥接: 发 .appleScriptCreateFolderRequested 通知，ContentView 接收。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — CreateFolderCommand 父类
//    - appleScriptCreateFolderRequested (Notification.Name, 主 file) — 桥接通知
//    - ContentViewModel.createFolderFromName / ContentView 端 — 接收通知建 folder
//

import os
import Foundation
import AppKit

// MARK: - Command 6: CreateFolderCommand (.sdef `create folder` command)
//   AppleScript: tell application "ImageGallery" to create folder "Vacation 2026"
//   行为: 跳过 alert 交互, 直接用传入 name 建 folder
//   桥接: 发 .appleScriptCreateFolderRequested 通知, ContentView 接收 → model.createFolderFromName
@objc(CreateFolderCommand)
nonisolated final class CreateFolderCommand: NSScriptCommand {
    private func _performMain() -> Int {
        
        // directParameter = nil → -1701。
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: CreateFolderCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "create folder command requires a folder name")
            return 0
        }
        let name: String
        if let str = directParameter as? String {
            name = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            name = descriptor.stringValue ?? ""
        } else {
            // 类型不对 → -1708。
            Logger.app.error("V6.95.53: CreateFolderCommand directParameter 无法解析 \(type(of: directParameter))")
            setScriptError(.generalError, message: "create folder requires a text string, got \(type(of: directParameter))")
            return 0
        }
        
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // trim 后空 → -1701。
            Logger.app.error("V6.95.53: CreateFolderCommand name 为空")
            setScriptError(.parameterMissing, message: "Folder name cannot be empty or whitespace")
            return 0
        }
        
        Logger.app.info("V6.95.53: CreateFolderCommand name=\(trimmed, privacy: .public)")
        NotificationCenter.default.post(
            name: .appleScriptCreateFolderRequested,
            object: nil,
            userInfo: ["name": trimmed]
        )
        // ContentView 端不返回 folder name；AppleScript 端拿 0 作为同步完成信号。
        return 0
            
        
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
