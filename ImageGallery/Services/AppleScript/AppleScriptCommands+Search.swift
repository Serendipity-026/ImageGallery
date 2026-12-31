//
//  AppleScriptCommands+Search.swift
//  ImageGallery
//
//  AppleScript `search` command.
//  AppleScript: tell application "ImageGallery" to search "beach"
//  行为: 设置 sidebar 搜索词 (model.grid.searchText)。
//  桥接: ExternalCommandBridge.search。
//  search 接受空 string (clear search) 但不能 nil。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — SearchCommand 父类
//    - ExternalCommandBridge — 类型化跨框架请求
//    - ContentViewModel.handleExternalCommand — 主窗口路由
//

import os
import Foundation
import AppKit

@objc(SearchCommand)
nonisolated final class SearchCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // search 接受空 string (clear search) 但不能 nil。
        guard let directParameter = directParameter else {
            Logger.app.error("SearchCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "search command requires a query string (empty to clear)")
            return ""
        }
        let query: String
        switch AppleScriptParameters.text(directParameter) {
        case .value(let value):
            query = value
        case .wrongType(let actualType):
            // 类型不对 → -1708 general error。
            Logger.app.error("SearchCommand directParameter 无法解析 \(actualType)")
            setScriptError(.generalError, message: "search requires a text string, got \(actualType)")
            return ""
        case .missing:
            Logger.app.error("SearchCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "search command requires a query string (empty to clear)")
            return ""
        }

        Logger.app.info("SearchCommand query=\(query, privacy: .private)")
        ExternalCommandBridge.post(.search(query))
        return query
    }
}
