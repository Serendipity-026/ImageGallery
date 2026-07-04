//
//  AppleScriptCommands+SetRating.swift
//  ImageGallery
//
//  V6.138.3: 抽 SetRatingCommand → AppleScriptCommands+SetRating.swift
//    抽 Command 3: SetRatingCommand (.sdef `set rating` command, 49 行)
//    AppleScript: tell application "ImageGallery" to set rating of photo 1 to 5
//    行为: 对当前单选 photo 调 ContentViewModel 评分
//    桥接: 发 appleScriptSetRatingRequested 通知, ContentView 接收
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - NSScriptCommand (AppKit) — SetRatingCommand 父类
//    - appleScriptSetRatingRequested (Notification.Name, 主 file) — 桥接通知
//    - ContentViewModel / ContentView 端 — 接收通知设评分
//

import os  // V6.169: Logger.app
import Foundation
import AppKit

// MARK: - Command 3: SetRatingCommand (.sdef `set rating` command)
//   AppleScript: tell application "ImageGallery" to set rating of photo 1 to 5
//   行为: 对当前单选 photo 调 ContentViewModel 评分
//   桥接: 发 appleScriptSetRatingRequested 通知, ContentView 接收
//   限制: 需要有 1 张单选 photo (跟 V-7.5 consumePendingPhotoId 同 selection 真相源)
@objc(SetRatingCommand)
nonisolated final class SetRatingCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // V6.95.53 (V-8 P4): 缺 directParameter → -1701 parameter missing
        guard let directParameter = directParameter else {
            Logger.app.error("V6.95.53: SetRatingCommand 缺 directParameter")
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
            // V6.95.53 (V-8 P4): 无法解析 (非 int / string / descriptor) → -1708 general error
            Logger.app.error("V6.95.53: SetRatingCommand 无法解析 directParameter \(type(of: directParameter))")
            setScriptError(.generalError, message: "set rating requires an integer value, got \(type(of: directParameter))")
            return nil
        }

        // V6.95.53 (V-8 P4): rating 越界 → -101 rating out of range
        //   .sdef 暴露 0-5, 越界应抛 error (跟 Photos 真版 PhotosSetRating 行为对齐)
        //   之前 (V-8 P1): max(0, min(5, rating)) 静默 clamp — AppleScript 端不知道值被改了
        guard rating >= 0 && rating <= 5 else {
            Logger.app.error("V6.95.53: SetRatingCommand rating \(rating) 越界 (0-5)")
            setScriptError(.ratingOutOfRange, message: "Rating must be 0-5, got \(rating)")
            return nil
        }

        Logger.app.info("V6.95.53: SetRatingCommand rating=\(rating)")

        // 发通知给 ContentViewModel
        NotificationCenter.default.post(
            name: .appleScriptSetRatingRequested,
            object: nil,
            userInfo: ["rating": rating]
        )
        return rating
    }
}
