//
//  ImmersivePhotoView+ZoomState.swift
//  ImageGallery
//
//  V6.153.1: 抽 var isZoomed + var zoomPercentText → 独立 file
//    - 跟 V6.144 Copy 范式一致: 纯 computed var 抽段到独立 file
//    - 跟 V6.96.33.2 / V6.96.37 范式一致: 改 internal — 跨 extension file 可见
//    - 业务 0 改动, computed var 跨 file 可见
//

import SwiftUI

extension ImmersivePhotoView {
    // V6.95.11: 缩放状态总开关 — true 时禁用 chrome 自动隐藏 + 翻页手势
    //   避免缩放时 chrome 突然消失 / 翻页导致用户操作被打断
    //   private var (非 @State) — computed property, 跟 zoomScale 同步, 不需要独立存储
    // V6.96.37: 改 internal — 跨 extension file
    var isZoomed: Bool { zoomScale > 1.01 }

    // V6.95.53 (V-7 P1 P1-1): zoom 百分比文字 — 智能 step
    //   round 整数 100/200/300/400 → 整数百分比
    //   1.0 → "Fit" (跟 Photos 真版行为一致)
    //   其他 (1.25 / 1.5 / 1.875 步长) → 普通百分比
    // V6.96.37: 改 internal — 跨 extension file
    var zoomPercentText: String {
        let percent = Int(zoomScale * 100)
        if percent == 100 { return "Fit" }
        if percent % 100 == 0 { return "\(percent)%" }
        return "\(percent)%"
    }
}
