//
//  ContentView.swift
//  ImageGallery
//
//  主视图。整体布局：顶部工具栏 / 三栏布局 / 底部状态栏。
//  状态管理：选中、侧边栏、搜索、缩略图大小、可见列表、导入进度、多选。
//  支持：拖拽导入、Delete 键删除、方向键切换图片、启动记忆、导入进度。
//  多选：⌘+点击加选、⇧+点击范围选择、⌘+A 全选、⌥+拖动框选、Esc 取消。
//
//  V3.6.52: 重构选中状态——3 @State (selectedPhoto/selectedIDs/lastSelectedID) 合并为
//  1 @State<SelectionState>；`selectedPhoto: Photo?` 改为 computed（从
//  selection.singleSelectedID + visiblePhotos 派生）；5+ 处 `selectedIDs = []; selectedPhoto = nil`
//  收成 1 行 `selection = .empty`；5+ 处 `visiblePhotos.filter { selectedIDs.contains($0.id) }`
//  收成 1 行 `selection.selectedPhotos(in: model.visiblePhotos)`；3 个 O(n) lookup
//  (selectedPhoto/model.singleSelectedPhoto/model.currentIndex) 合并为 1 个 `model.resolvedSingle`。
//
//  V6.124 (R-13 a11y P0-c): 加 1 a11y modifier (整体 app-level landmark)
//    .accessibilityLabel(Copy.a11yAppLabel) + 配合 L210 .navigationTitle(model.grid.currentViewTitle)
//    VoiceOver 进 app 朗读 "图库, 全部, 标题" 1 次, 然后能 focus 到 toolbar / grid / detail
//    跟 V6.122 PhotoGridView V6.123 DetailView 整体 landmark 同 pattern
//    V6.121 P0-c 写的 ".navigationTitle 同步" 已经存在 (L210) — 不需要重复
//    0 业务逻辑改动
//

import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers


struct ContentView: View {
    var body: some View { bodyContent }
}

#Preview {
    ContentView(settings: UserSettings())
        .frame(width: 1000, height: 700)
}

