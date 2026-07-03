//
//  TimeConstants.swift
//  ImageGallery
//
//  V6.206.1: 时间相关常量集中化 (audit A.1 hardcoded 86400 修法)
//
//  之前: 86400 magic number 散落在 RecycleBinService.swift:102 (回收站过期 cut-off)
//        + PhotoStats+Relations.swift:64, 66 (剩余天数计算), 三处硬编码易算错
//  现在: 单一真相源, 改常量只改一处; 同时把 60 / 3600 / 86400 三档常用时间档位一起沉淀
//
//  约束 (与项目 0-dep + @MainActor + @Observable 一致):
//   - enum (无 case) + static let 不可变 TimeInterval —— 编译期类型安全
//   - 不引入新依赖
//   - 跟 Config/UserDefaultsKeys.swift V6.95.1 范式对齐 (audit C22)
//

import Foundation

/// V6.206.1: 时间常量集中化 (audit A.1)
enum TimeConstants {
    /// 一分钟的秒数
    static let secondsPerMinute: TimeInterval = 60
    /// 一小时的秒数
    static let secondsPerHour: TimeInterval = 3_600
    /// 一天的秒数 (24h × 60min × 60s = 86_400)
    static let secondsPerDay: TimeInterval = 86_400
    /// V6.229.1: 一秒的纳秒数 (1_000_000_000ns) — Task.sleep 等待使用
    ///   之前 ContentViewModel+Toast:46 + ImmersivePhotoView+Chrome:38 硬编码 1_000_000_000
    ///   跟 secondsPerDay 同范式, 改常量只改一处
    static let nanosecondsPerSecond: UInt64 = 1_000_000_000
}
