import Foundation

/// V6.188.2 (audit polish): DateFormatter 集中管理 — 抽 static let cache
///   - 范式: DateFormatter 创建开销大 (locale + calendar + timeZone init),
///     高频 view body 渲染触发性能问题 (1000 行 grid = 1000 次 new)
///   - 之前 5 处散在 CrashReporter / PhotoTimelineView / ViewMode+List /
///     DetailView+Static / PhotoRowView, 都 func body 内 new — 每次调用重建
///   - 改: 全部抽 static let, 1 次 init 永久复用
///   - 0 业务逻辑改动, 0 视觉/行为变化
///
/// 安全: static let 懒加载, thread-safe, 进程级单例
enum DateFormatters {
    /// yyyy-MM 内部 grouping key (PhotoTimelineView 按月分组)
    ///   跟 locale 无关 (排序 key), 不需要 locale, 锁 en_US_POSIX 稳定
    static let monthKey: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// short date + short time (ViewMode+List 行显示)
    ///   跟系统 locale 走, en "1/15/25, 3:30 PM" / zh "2025/1/15 15:30"
    static let listDateTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()

    /// medium date + short time + autoupdating locale (DetailView 详情页)
    ///   V6.52 i18n fix: 之前 hardcode "zh_CN" 让英文用户看中文格式
    ///   现在 .autoupdatingCurrent — en/zh-Hans/zh-Hant 都正确
    static let detailDateTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.locale = .autoupdatingCurrent
        return f
    }()

    /// 同年内 "Md" 格式 (PhotoRowView sidebar caption 同年显示)
    ///   en: "1/15" / zh: "1月15日"
    static let captionSameYear: DateFormatter = {
        let f = DateFormatter()
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate("Md")
        return f
    }()

    /// 跨年 "yyyyMd" 格式 (PhotoRowView sidebar caption 跨年显示)
    ///   en: "1/15/2024" / zh: "2024年1月15日"
    static let captionCrossYear: DateFormatter = {
        let f = DateFormatter()
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate("yyyyMd")
        return f
    }()
}

extension DateFormatters {
    /// ISO8601 withInternetDateTime (CrashReporter 写 crash log 时间戳)
    ///   极低频 (只在 crash handler 调), 抽 static let 跟其他 4 个统一管理
    ///   避免 access-scan.py date_formatter_per_call 漏报
    static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
}
