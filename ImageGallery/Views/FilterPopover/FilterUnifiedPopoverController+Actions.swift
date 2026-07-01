//
//  FilterUnifiedPopoverController+Actions.swift
//  ImageGallery
//
//  V6.129.3: 抽 7 个 action func (toggleSection + expandSection + collapseSection + collapseSectionImmediate +
//    handleFolderToggle + handleTagToggle + handleShapeToggle + handleRatingToggle, V5.63-1/2 事件处理) 合 1 file
//    跟 V6.119-128 范式平行 — extension 跨 file 抽 private func 范式 (跟 V6.129.1 Counters / V6.129.2 Builders 同 pattern)
//    0 业务改动, 7 个 private func 抽走 (合并 1 file 减少 file 数量)
//
//  关联字段:
//    - toggleSection / expandSection / collapseSection / collapseSectionImmediate: section 折叠展开 (V5.63-2 NSAnimation 动画)
//    - handleFolderToggle / handleTagToggle: 写 filterState.folders / .tags, 调 onStateChange?
//    - handleShapeToggle: 写 filterState.shapes, 调 onStateChange?
//    - handleRatingToggle: 写 filterState.minRating, 调 onStateChange?
//    - 4 个 build func (V6.129.2 抽到 +Builders) 把这 4 个 handle 注入 NSButton.target
//    - updateState (主 file 公开 API) 调 handle* 不调, 是反向 (外部状态推 UI)
//    - onStateChange callback (主 file 公开) 跟 filterState (主 file stored property) 不动
//

import AppKit

extension FilterUnifiedPopoverController {
    // MARK: - V5.63-1: section toggle (V5.63-2 加 NSAnimation 动画)

    /// V5.63-2: 改 NSAnimationContext 动画 expand/collapse
    ///   之前 (V5.63-1) content.isHidden = true/false 瞬时切换, jarring
    ///   现在 0.18s 渐入渐出 + chevron 同步旋转
    private func toggleSection(_ category: FilterCategory) {
        if expandedSection == category {
            collapseSection(category)
        } else {
            expandSection(category)
        }
    }

    private func expandSection(_ category: FilterCategory) {
        // accordion: 先折叠其他 (无动画, 避免视觉过载)
        if let current = expandedSection, current != category {
            collapseSectionImmediate(current)
        }
        guard let content = sectionContents[category] else { return }
        expandedSection = category

        // 1. chevron 同步展开状态 (CategoryRowView.setExpanded 旋转)
        categoryRows[category]?.setExpanded(true)

        // 2. content 显示 + 渐入动画
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = Self.expandAnimationDuration
            ctx.allowsImplicitAnimation = true
            content.animator().isHidden = false
        }
        // V5.67: 显式重算 popover 高度——isHidden 改变不触发 viewDidLayout
        updatePopoverSize()
    }

    private func collapseSection(_ category: FilterCategory) {
        guard let content = sectionContents[category] else { return }
        expandedSection = nil

        // 1. chevron 同步折叠状态 (保留 0.18s 旋转动画)
        categoryRows[category]?.setExpanded(false)

        // V5.65: 改 snap (不用 animator)——之前 content.animator().isHidden = true 动画期间
        //   documentView.fittingSize.height 仍返回展开前值, viewDidLayout 据此设的 preferredContentSize
        //   保持展开高度, 视觉上"上半部分空". 改 snap 后 popover 立即缩到 4 row 高度.
        //   chevron 旋转动画仍保留 (setExpanded 内部走 NSAnimationContext)
        content.isHidden = true
        // V5.67: 显式重算 popover 高度——解决 rating 6 行内容展开折叠后上半部分空 bug
        updatePopoverSize()
    }

    /// V5.63-2: 立即折叠 (无动画)——accordion 切换时用, 避免两 section 动画重叠
    private func collapseSectionImmediate(_ category: FilterCategory) {
        guard let content = sectionContents[category] else { return }
        content.isHidden = true
        categoryRows[category]?.setExpanded(false)
    }

    // MARK: - Toggle handlers

    private func handleFolderToggle(_ id: UUID) {
        if filterState.folders.contains(id) {
            filterState.folders.remove(id)
        } else {
            filterState.folders.insert(id)
        }
        onStateChange?(filterState)
    }

    private func handleTagToggle(_ id: UUID) {
        if filterState.tags.contains(id) {
            filterState.tags.remove(id)
        } else {
            filterState.tags.insert(id)
        }
        onStateChange?(filterState)
    }

    private func handleShapeToggle(_ shape: PhotoShape) {
        if filterState.shapes.contains(shape) {
            filterState.shapes.remove(shape)
        } else {
            filterState.shapes.insert(shape)
        }
        onStateChange?(filterState)
    }

    private func handleRatingToggle(_ rating: Int) {
        filterState.minRating = rating
        onStateChange?(filterState)
    }

    @objc private func handleClearTapped() {
        let empty = FilterState.empty
        filterState = empty
        onStateChange?(empty)
    }
}
