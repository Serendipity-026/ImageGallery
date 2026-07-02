//
//  PopoverItemFactory.swift
//  ImageGallery
//
//  V6.160 拆 3 file (主 file 收口):
//    - PopoverItemFactory.swift (本 file, 50 行): 头 + enum PopoverItemFactory {} namespace 占位 + import AppKit
//    - PopoverItemFactory+CheckItem.swift (V6.160.1, 59 行): 段 1-2 (checkbox item + 1 列 list)
//      - makeCheckItem (V4.36.x #5 + V4.58.0 checkbox item, labelColor + .byTruncatingMiddle)
//      - makeOneColumnCheckList (V4.63.0 1 列 checkbox 列表容器, generic)
//    - PopoverItemFactory+Segment.swift (V6.160.2, 123 行): 段 3-5 (segment 全部)
//      - makeSegmentRow (V4.42.0 segmentGap, segment row 容器)
//      - makeIconOnlySegmentItem (V4.36.x #1 + V4.68.0 isBordered=false)
//      - applySegmentStyle (V4.41.1 + V4.62.0 + V4.68.0 + V4.69.0 + V4.72.0 精修, 74 行最大段)
//    - PopoverItemFactory+ClosureButton.swift (V6.160.3, 81 行): final class ClosureButton
//      - NSButton closure 包装 (避免 NSButton.action 只能 #selector)
//      - V4.81.0 改 internal (PopoverItemFactory 跨文件用)
//      - V5.88 加 hover 状态 (4% labelColor bg)——filter popover checkbox 鼠标悬停视觉反馈
//
//  V4.81.0 NEW: 抽 FilterPopoverViewController 内 6 个工厂方法
//    解决单文件 740 行胖 VC 痛点
//    为 Phase 2+ 拆 2 层 popover 重构预备（4 个子 popover 共用这些工厂）
//
//  从 FilterPopoverViewController 抽出的 5 个方法 (V6.62 P4.7 删 makeIconTextSegmentItem)：
//    1. makeCheckItem(label:isOn:action:)           —— V4.36.x #5 范式 + V4.58.0 截断
//    2. makeOneColumnCheckList(items:itemBuilder:) —— V4.63.0 1 列化
//    3. makeSegmentRow()                            —— V4.42.0 segmentGap
//    4. makeIconOnlySegmentItem(...)                —— V4.36.x #1 + V4.68.0 isBordered=false
//    5. applySegmentStyle(...)                      —— V4.41.1 + V4.62.0 + V4.68.0 + V4.69.0 + V4.72.0 精修
//    6. makeIconTextSegmentItem(...)                —— V4.45.1 icon + text [V6.62 P4.7 删, 11 LOC dead code]
//
//  Why 抽 enum：
//    - 5 个方法都是 static（无状态）——enum 是 Swift 命名空间惯例
//    - 跨 view controller 共用（4 个二级 popover 都需）——不能 fileprivate
//    - ClosureButton 改 internal（去掉 private）——跨文件用
//
//  V6.160 拆 3 file (3 commit 拆法):
//    V6.160.1: 抽 段 1-2 → +CheckItem.swift (主 file 245 → 202, -17%)
//    V6.160.2: 抽 段 3-5 → +Segment.swift (主 file 202 → 95, -53%)
//    V6.160.3: 抽 ClosureButton → +ClosureButton.swift (主 file 95 → 50, -47%)
//
//  范式: 纯 enum extension 段抽到独立 file + 顶层类型整块抽到独立 file, 跟 V6.156 / V6.157 / V6.158 / V6.159 范式一致
//    0 业务逻辑改动, 0 调用方变化 (PopoverItemFactory.makeCheckItem / .makeSegmentRow / .applySegmentStyle 直接访问不变)
//
import AppKit

/// V4.81.0: popover item 工厂——所有 FilterPopover 子 popover 共用
///   5 个方法都是 static（无状态）——enum 是 Swift 命名空间惯例
enum PopoverItemFactory {

}
