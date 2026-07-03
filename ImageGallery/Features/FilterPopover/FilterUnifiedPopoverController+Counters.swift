//
//  FilterUnifiedPopoverController+Counters.swift
//  ImageGallery
//
//  V6.129.1: 抽 updateSectionHeaderCounts + count + summary (V5.63-1 header count badge 同步) 合 1 file
//    跟 V6.119-128 范式平行 — extension 跨 file 抽 private func 范式 (跟 V6.128.1 Tap / V6.128.2 Masonry 同 pattern)
//    0 业务改动, 3 个 private func 抽走 (合并 1 file 减少 file 数量)
//
//  关联字段:
//    - CategoryRowView.update(count:summary:) (Views/FilterPopover/CategoryRowView.swift) — updateSectionHeaderCounts 调它
//    - FilterCategory.allCases (Models/FilterCategory.swift) — 4 档: .folder / .tag / .shape / .rating
//    - FilterState (Models/FilterState.swift) — count/summary 读它
//

import AppKit

extension FilterUnifiedPopoverController {
    /// V5.63-1: 更新 4 section header 的 count badge——updateState 时同步
    ///   用 CategoryRowView.update(count:summary:) 增量更新
    func updateSectionHeaderCounts() {  // V6.220: 改 no modifier 跟 V6.219 范式
        for category in FilterCategory.allCases {
            guard let row = categoryRows[category] else { continue }
            let count = count(for: category)
            let summary = summary(for: category)
            row.update(count: count, summary: summary)
        }
    }

    private func count(for category: FilterCategory) -> Int {
        switch category {
        case .folder: return filterState.folders.count
        case .tag: return filterState.tags.count
        case .shape: return filterState.shapes.count
        case .rating: return filterState.minRating > 0 ? 1 : 0
        // V6.204: @unknown default 兜底 — 未来 FilterCategory 加新 case 返 0 (V6.178.5 范式)
        @unknown default: return 0
        }
    }

    private func summary(for category: FilterCategory) -> String? {
        if category == .rating, filterState.minRating > 0 {
            return "≥ \(filterState.minRating) ★"
        }
        return nil
    }
}
