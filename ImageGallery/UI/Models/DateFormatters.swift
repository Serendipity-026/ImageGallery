import Foundation

/// Shared date formatter cache.
/// DateFormatter setup is relatively expensive, so views and services reuse
/// these process-wide lazy singletons.
enum DateFormatters {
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
