//
//  AppleScriptCommands+SetRating.swift
//  ImageGallery
//
//  AppleScript `set rating` command.
//  AppleScript: tell application "ImageGallery" to set rating of photo 1 to 5
//  行为: 对当前单选 photo 调 ContentViewModel 评分。
//  桥接: ExternalCommandBridge.setRating。
//
//  关联字段:
//    - NSScriptCommand (AppKit) — SetRatingCommand 父类
//    - ExternalCommandBridge — 类型化跨框架请求
//    - ContentViewModel.handleExternalCommand — 主窗口路由
//

import os
import Foundation
import AppKit

@objc(SetRatingCommand)
nonisolated final class SetRatingCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // 缺 directParameter → -1701 parameter missing。
        guard let directParameter = directParameter else {
            Logger.app.error("SetRatingCommand 缺 directParameter")
            setScriptError(.parameterMissing, message: "set rating command requires a rating value (0-5)")
            return nil
        }
        // 解析 rating 整数 (0-5)
        let rating: Int
        if let int = directParameter as? Int {
            rating = int
        } else if let str = directParameter as? String, let int = Int(str) {
            rating = int
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            rating = Int(descriptor.int32Value)
        } else {
            // 无法解析 (非 int / string / descriptor) → -1708 general error。
            Logger.app.error("SetRatingCommand 无法解析 directParameter \(type(of: directParameter))")
            setScriptError(.generalError, message: "set rating requires an integer value, got \(type(of: directParameter))")
            return nil
        }

        // rating 越界 → -101 rating out of range。
        guard rating >= 0 && rating <= 5 else {
            Logger.app.error("SetRatingCommand rating \(rating) 越界 (0-5)")
            setScriptError(.ratingOutOfRange, message: "Rating must be 0-5, got \(rating)")
            return nil
        }

        Logger.app.info("SetRatingCommand rating=\(rating)")

        ExternalCommandBridge.post(.setRating(rating))
        return rating
    }
}
