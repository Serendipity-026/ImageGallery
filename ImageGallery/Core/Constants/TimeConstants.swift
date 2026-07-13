//
//  TimeConstants.swift
//  ImageGallery
//
//  时间相关常量集中化。
//
//  约束 (与项目 0-dep + @MainActor + @Observable 一致):
//   - enum (无 case) + static let 不可变 TimeInterval —— 编译期类型安全
//   - 不引入新依赖
//

import Foundation

/// 时间常量集中化。
enum TimeConstants {
    /// 一分钟的秒数
    static let secondsPerMinute: TimeInterval = 60
    /// 一小时的秒数
    static let secondsPerHour: TimeInterval = 3_600
    /// 一天的秒数 (24h × 60min × 60s = 86_400)
    static let secondsPerDay: TimeInterval = 86_400
    /// 一秒的纳秒数，供 Task.sleep 等待使用。
    static let nanosecondsPerSecond: UInt64 = 1_000_000_000
}
