//
//  ContentView+Bindings.swift
//  ImageGallery
//
//  Bindable helpers shared by ContentView extension files.
//

import Foundation
import SwiftUI

extension ContentView {
    // V5.52-3: @Bindable shadow @State model——macOS 14+ 推荐模式
    //   让 body 内的 $model.X 走 Bindable dynamicMember subscript → Binding<T>
    //   pane builders 也 shadow 一份, 各自 body 范围独立
    // V6.28: Grid 业务 binding 走 bindableGrid (Bindable<GridViewModel>)——Core 仍 bindableModel
    var bindableModel: Bindable<ContentViewModel> { Bindable(model) }
    var bindableGrid: Bindable<GridViewModel> { Bindable(model.grid) }

    // V4.0.0: 抽出 importDuplicateCheck 状态到 binding（让 type-check 过得去）
    // V5.52-4: importDuplicateCheck 走 model, 这里直接构造 binding
    var showingDuplicateCheck: Binding<Bool> {
        Binding(
            get: { model.importVM.importDuplicateCheck != nil },
            set: { if !$0 { model.importVM.importDuplicateCheck = nil } }
        )
    }

    // V4.0.0: 抽出批量删除确认 title（避免 body 内 string interpolation 触发 type-check 超时）
    // V5.52-4: 走 Copy 字典

}
