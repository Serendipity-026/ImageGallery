import Foundation

/// Shared date formatter cache.
/// DateFormatter setup is relatively expensive, so views and services reuse
/// these process-wide lazy singletons.
enum DateFormatters {
    /// yyyy-MM 内部 grouping key (PhotoTimelineView 按月分组)
    ///   跟 locale 无关 (排序 key), 不需要 locale, 锁 en_US_POSIX 稳定
    static let monthKey: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// yyyy-MM-dd internal grouping key for day-level timeline sections.
    static let dayKey: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// short date + short time (PhotoListView 行显示)
    ///   跟系统 locale 走, en "1/15/25, 3:30 PM" / zh "2025/1/15 15:30"
    static let listDateTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()

    /// medium date + short time + autoupdating locale (DetailView 详情页)
    static let detailDateTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.locale = .autoupdatingCurrent
        return f
    }()

    /// 同年内 "Md" 格式
    ///   en: "1/15" / zh: "1月15日"
    static let captionSameYear: DateFormatter = {
        let f = DateFormatter()
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate("Md")
        return f
    }()

    /// 跨年 "yyyyMd" 格式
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
    static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
}
