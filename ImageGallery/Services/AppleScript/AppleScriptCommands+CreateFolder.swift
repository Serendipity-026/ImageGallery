//
//  AppleScriptCommands+CreateFolder.swift
//  ImageGallery
//
//  V6.138.6: 抽 CreateFolderCommand → AppleScriptCommands+CreateFolder.swift
//    抽 Command 6: CreateFolderCommand (.sdef `create folder` command, 42 行)
//    AppleScript: tell application "ImageGallery" to create folder "Vacation 2026"
//    行为: 跳过 alert 交互, 直接用传入 name 建 folder
//    桥接: 发 .appleScriptCreateFolderRequested 通知, ContentView 接收 → model.createFolderFromName
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - NSScriptCommand (AppKit) — CreateFolderCommand 父类
//    - appleScriptCreateFolderRequested (Notification.Name, 主 file) — 桥接通知
//    - ContentViewModel.createFolderFromName / ContentView 端 — 接收通知建 folder
//

import os  // V6.169: Logger.app
import Foundation
import AppKit

// MARK: - Command 6: CreateFolderCommand (.sdef `create folder` command)
//   AppleScript: tell application "ImageGallery" to create folder "Vacation 2026"
//   行为: 跳过 alert 交互, 直接用传入 name 建 folder
//   桥接: 发 .appleScriptCreateFolderRequested 通知, ContentView 接收 → model.createFolderFromName
@objc(CreateFolderCommand)
nonisolated final class CreateFolderCommand: NSScriptCommand {
    private func _performMain() -> Int {
        
        // V6.95.53 (V-8 P4): directParameter = nil → -1701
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
            // V6.95.53 (V-8 P4): 类型不对 → -1708
            Logger.app.error("V6.95.53: CreateFolderCommand directParameter 无法解析 \(type(of: directParameter))")
            setScriptError(.generalError, message: "create folder requires a text string, got \(type(of: directParameter))")
            return 0
        }
        
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // V6.95.53 (V-8 P4): trim 后空 → -1701 (跟 nil 同样视为缺有效值)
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
        // V6.166.34.8: return 0 (Int) 替代 return trimmed (String)
        //   之前: V6.166.34.7 把 _performMain 改 Int, CreateFolder 的成功 path return trimmed (folder name) 跟 Int 不匹配
        //         报 "Cannot convert return expression of type 'String' to return type 'Int'"
        //   修: return 0 — AppleScript 端拿 exit code, 跟 AddTagCommand (V6.166.34.7) 范式一致
        //   行为兼容: ContentView 端不返回 folder name (NotificationCenter 是单向, V6.95.53 注释),
        //             AppleScript sdef 也没声明返回 type, 0 等价 trimmed 在 AppleScript 端表现
        return 0
            
        
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
