//
//  FilterUnifiedPopoverController+Builders.swift
//  ImageGallery
//
//  V6.129.2: 抽 makeSectionContent + 4 build func (V5.63-1 section content 构建) 合 1 file
//    跟 V6.119-128 范式平行 — extension 跨 file 抽 private func 范式 (跟 V6.129.1 Counters 同 pattern)
//    0 业务改动, 5 个 private func 抽走 (合并 1 file 减少 file 数量)
//
//  关联字段:
//    - makeSectionContent: 4 档 section content 容器 (folder/tag NSStackView / shape 3 icon / rating 6 rows)
//    - buildFolderList / buildTagList: 调 NSButton checkbox, 注入 checkButtons dict 跟 handleFolderToggle/handleTagToggle
//    - buildShapeRow: 3 个 NSButton (square/landscape/portrait), 注入 shapeButtons
//    - buildRatingRows: 6 个 RatingRowView (1-5★ + 任意), 注入 ratingRows dict 跟 handleRatingToggle
//    - @State checkButtons/shapeButtons/ratingRows (主 file) — build 注入
//    - 公开 API setDataSource (主 file) 跟 availableFolders/Tags (主 file stored property) 不动
//

import AppKit

extension FilterUnifiedPopoverController {
    // MARK: - Section content 构建

    /// V5.63-1: 给定 category 构建 section content 容器——checkbox list / 3 icon row / 6 star rows
    ///   每个 section 用统一 VStack 容器, padding 与 CategoryRowView 12pt 左对齐
    private func makeSectionContent(for category: FilterCategory) -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6  // V5.68: 4→6pt——checkbox 间距再宽, 仿 Photos (item 之间留 6pt)
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: Self.sectionContentPadding),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -Self.sectionContentPadding),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),     // V5.68: 4→6pt
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -6)  // V5.68: 4→6pt
        ])

        switch category {
        // V6.204: @unknown default 兜底 — 未来 FilterCategory 加新 case 走 .folder (V6.178.5 范式)
        @unknown default: return container  // 未来 FilterCategory 加新 case 走空 container (V6.178.5 范式)
        case .folder:
            buildFolderList(into: stack)
        case .tag:
            buildTagList(into: stack)
        case .shape:
            buildShapeRow(into: stack)
        case .rating:
            buildRatingRows(into: stack)
        }
        return container
    }

    /// folder checkbox list——V4.86.0 范式
    private func buildFolderList(into stack: NSStackView) {
        // 复用 V5.62-2 的 [weak self] + 存 checkButtons 模式
        for folder in availableFolders {
            let button = PopoverItemFactory.makeCheckItem(
                label: folder.name,
                isOn: filterState.folders.contains(folder.id)
            ) { [weak self] in
                self?.handleFolderToggle(folder.id)
            }
            checkButtons[folder.id] = button
            stack.addArrangedSubview(button)
        }
    }

    /// tag checkbox list——V4.87.0 范式, V5.62-1 加 # 前缀
    private func buildTagList(into stack: NSStackView) {
        for tag in availableTags {
            let button = PopoverItemFactory.makeCheckItem(
                label: "#\(tag.name)",
                isOn: filterState.tags.contains(tag.id)
            ) { [weak self] in
                self?.handleTagToggle(tag.id)
            }
            checkButtons[tag.id] = button
            stack.addArrangedSubview(button)
        }
    }

    /// shape 3 icon row——V4.88.0 范式
    private func buildShapeRow(into stack: NSStackView) {
        let row = PopoverItemFactory.makeSegmentRow()
        for shape in PhotoShape.allCases {
            let button = PopoverItemFactory.makeIconOnlySegmentItem(
                icon: shape.icon,
                isActive: filterState.shapes.contains(shape),
                iconSize: 22  // V5.5: 22pt 让 aspect ratio 可见
            ) { [weak self] in
                self?.handleShapeToggle(shape)
            }
            shapeButtons[shape] = button
            row.addArrangedSubview(button)
        }
        stack.addArrangedSubview(row)
    }

    /// rating 6 rows——V5.5 macOS Photos 风格
    private func buildRatingRows(into stack: NSStackView) {
        let contentWidth = Self.preferredWidth - 2 * Self.outerPadding - 2 * Self.sectionContentPadding

        let allRow = RatingRowView(
            filledCount: 0,
            label: Copy.sidebarAll,
            isActive: filterState.minRating == 0,
            width: contentWidth
        ) { [weak self] in
            self?.handleRatingToggle(0)
        }
        ratingRows[0] = allRow
        stack.addArrangedSubview(allRow)

        for n in 1...5 {
            let row = RatingRowView(
                filledCount: n,
                label: Copy.filterPopoverMinRating(n),
                isActive: filterState.minRating == n,
                width: contentWidth
            ) { [weak self] in
                self?.handleRatingToggle(n)
            }
            ratingRows[n] = row
            stack.addArrangedSubview(row)
        }
    }
}
