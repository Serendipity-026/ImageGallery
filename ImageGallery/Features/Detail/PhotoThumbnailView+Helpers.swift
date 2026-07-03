//
//  PhotoThumbnailView+Helpers.swift
//  ImageGallery
//
//  V6.127.1: 抽 ConditionalDraggableModifier (V6.22.8 Photos 范式条件 .draggable) 到独立 file
//    跟 V6.119-126 范式平行 — private struct 抽 file (跟 V6.126.1 SidebarWidthKey 同 pattern)
//    0 业务改动, 1 ViewModifier 抽走
//
//  关联字段:
//    - PhotoCellContent (主 file L61-) 调 .modifier(ConditionalDraggableModifier(...))
//    - PhotoDragItem (Models/Photo/PhotoDragItem.swift)
//

import Foundation
import SwiftUI

// V6.22.8: 条件 .draggable modifier — Photos.app 范式
//   只在 cell 已选中时启用 .draggable (item drag 到 Finder / sidebar folder)
//   未选 cell 拖 = 让父 VStack 的 marqueeSelectionGesture 接管 (selection 替换)
//   之前无条件 .draggable → AppKit NSItemProvider 抢父 simultaneousGesture 的 DragGesture.onEnded
//   → marquee 选区不应用 (selection 不变)
//   SwiftUI .draggable 不直接支持 Optional payload, 用 ViewModifier 包装实现条件应用
struct ConditionalDraggableModifier<Preview: View>: ViewModifier {
    let isDraggable: Bool  // cell 是否已选中
    let payload: PhotoDragItem
    @ViewBuilder let preview: () -> Preview

    func body(content: Content) -> some View {
        if isDraggable {
            content.draggable(payload) { preview() }
        } else {
            content
        }
    }
}
