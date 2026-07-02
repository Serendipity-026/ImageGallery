//
//  FilterUnifiedPopoverController+Sync.swift
//  ImageGallery
//
//  V6.157.3: 抽 数据源 + 状态同步 段 → 独立 file
//    - 段 7 (数据源): availableFolders/Tags + setDataSource(folders:tags:)
//    - 段 8 (状态同步): updateState(newState:) — V5.62-2 沿用, 4 section 视觉实时同步
//      (folder+tag checkbox / shape segment active / rating row active / section header count badge)
//    - 跟 V6.156 / V6.157.1 / V6.157.2 范式一致: 纯 class extension 段抽到独立 file
//    - 主 file 77 → 33 (-44 行, -57%)
//    - 业务 0 改动, 引用方 .setDataSource / .updateState 不变
//

import AppKit

extension FilterUnifiedPopoverController {
    // MARK: - 数据源
    // V6.169.17: 2 stored (availableFolders / availableTags) 从 +Sync 搬主 file (Swift 禁止 extension stored property, V6.157.3 漏修)


    /// V5.63-1: 由 coordinator 在 makeChildViewController (旧路径) 或 init 时注入
    ///   旧子 popover 接 onStateChange 后通过此 setter 更新内部数据
    func setDataSource(folders: [Folder], tags: [Tag]) {
        self.availableFolders = folders
        self.availableTags = tags
    }


    // MARK: - 状态同步 (V5.62-2 沿用)

    /// V5.62-2: 外部 filterState 变化——实时同步 4 个 section 视觉
    ///   现在 4 section 在 1 个 VC 内——只需 rebuild visual, 无需跨 VC 通讯
    func updateState(_ newState: FilterState) {
        self.filterState = newState
        // folder + tag: checkbox state
        for (id, button) in checkButtons {
            if availableFolders.contains(where: { $0.id == id }) {
                button.state = newState.folders.contains(id) ? .on : .off
            } else if availableTags.contains(where: { $0.id == id }) {
                button.state = newState.tags.contains(id) ? .on : .off
            }
        }
        // shape: segment active 视觉
        for (shape, button) in shapeButtons {
            PopoverItemFactory.applySegmentStyle(
                button,
                isActive: newState.shapes.contains(shape),
                text: nil,
                symbolName: shape.icon,
                iconSize: 22
            )
        }
        // rating: row active
        for (rating, row) in ratingRows {
            row.setActive(rating == newState.minRating)
        }
        // section header count badge 同步
        updateSectionHeaderCounts()
    }
}
