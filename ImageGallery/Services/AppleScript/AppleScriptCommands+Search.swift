//
//  AppleScriptCommands+Search.swift
//  ImageGallery
//
//  AppleScript `search` command.
//  AppleScript: tell application "ImageGallery" to search "beach"
//  行为: 设置 sidebar 搜索词 (model.grid.searchText)。
//  桥接: 发 .appleScriptSearchRequested 通知，ContentView 接收。
//  search 接受空 string (clear search) 但不能 nil。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — SearchCommand 父类
//    - appleScriptSearchRequested (Notification.Name, 主 file) — 桥接通知
//    - ContentViewModel / ContentView 端 — 接收通知设 searchText
//

import os
import Foundation
import AppKit

// MARK: - Command 5: SearchCommand (.sdef `search` command)
//   AppleScript: tell application "ImageGallery" to search "beach"
//   行为: 设置 sidebar 搜索词 (model.grid.searchText)
//   桥接: 发 .appleScriptSearchRequested 通知, ContentView 接收
@objc(SearchCommand)
nonisolated final class SearchCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // search 接受空 string (clear search) 但不能 nil。
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: SearchCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "search command requires a query string (empty to clear)")
            return ""
        }
        let query: String
        if let str = directParameter as? String {
            query = str
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            query = descriptor.stringValue ?? ""
        } else {
            // 类型不对 → -1708 general error。
            Logger.app.error("V6.95.53: SearchCommand directParameter 无法解析 \(type(of: directParameter))")
            setScriptError(.generalError, message: "search requires a text string, got \(type(of: directParameter))")
            return ""
        }

        Logger.app.info("V6.95.53: SearchCommand query=\(query, privacy: .public)")
        NotificationCenter.default.post(
            name: .appleScriptSearchRequested,
            object: nil,
            userInfo: ["query": query]
        )
        return query
    }
}
