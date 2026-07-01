//
//  DetailView+Static.swift
//  ImageGallery
//
//  DetailView static helper (formatDate) + V6.152 access follow-up 注释
//  V6.96.40.2: 从 DetailView.swift 抽出 — 1 抽 18 行 (1-indexed 88-105)
//    - internal static func formatDate (供 DetailInfoCard.swift:67 跨 file 调用)
//    - V6.152 (UI refactor follow-up) 注释保留 (跟 formatDate 配套, 解释 access 修)
//
//  V6.129: 抽 5 subview 时漏改 access control
//   V6.129 CHANGELOG 写 "formatFileSize / formatDate 改 internal static (供 subview 跨 file 调用)"
//   实际 V6.129 改 access control 时漏改 (commit 里只改 computed view 抽 subview, 没改这行 private func)
//   DetailInfoCard.swift:67 `DetailView.formatDate(photo.importedAt)` 编译报
//   "Cannot convert value of type '@Sendable (Date) -> String' to expected argument type 'String'"
//   根因: 写 `DetailView.formatDate` (隐式 unbound instance method reference) 时 Swift 返回 curried 函数
//     reference `(DetailView) -> (Date) -> String` 在 Swift 5.10+ 推成 `@Sendable (Date) -> String`,
//     但 `InfoRow(text:)` 要 `String` (调用结果) 而非函数 reference
//   修: `private func` → `internal static func` (跟 V6.129 设计一致)
//   0 业务逻辑改动, 0 视觉/行为变化
//  V6.52 (i18n bug fix): 之前 hardcode "zh_CN" 让英文用户看中文日期格式
//   现在用 .autoupdatingCurrent 走系统 locale — en/zh-Hans/zh-Hant 都正确
//

import Foundation

extension DetailView {
    // V6.152 (UI refactor follow-up): 修 V6.129 抽 5 subview 时漏改 formatDate access
    //   V6.129 CHANGELOG 写 "formatFileSize / formatDate 改 internal static (供 subview 跨 file 调用)"
    //   实际 V6.129 改 access control 时漏改 (commit 里只改 computed view 抽 subview, 没改这行 private func)
    //   DetailInfoCard.swift:67 `DetailView.formatDate(photo.importedAt)` 编译报
    //   "Cannot convert value of type '@Sendable (Date) -> String' to expected argument type 'String'"
    //   根因: 写 `DetailView.formatDate` (隐式 unbound instance method reference) 时 Swift 返回 curried 函数
    //     reference `(DetailView) -> (Date) -> String` 在 Swift 5.10+ 推成 `@Sendable (Date) -> String`,
    //     但 `InfoRow(text:)` 要 `String` (调用结果) 而非函数 reference
    //   修: `private func` → `internal static func` (跟 V6.129 设计一致)
    //   0 业务逻辑改动, 0 视觉/行为变化
    static func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        // V6.52 (i18n bug fix): 之前 hardcode "zh_Cn" 让英文用户看中文日期格式
        //   现在用 .autoupdatingCurrent 走系统 locale — en/zh-Hans/zh-Hant 都正确
        formatter.locale = .autoupdatingCurrent
        return formatter.string(from: date)
    }
}
