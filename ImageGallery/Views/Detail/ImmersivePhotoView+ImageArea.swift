//
//  ImmersivePhotoView+ImageArea.swift
//  ImageGallery
//
//  Immersive 大图渲染主区 — ZStack 含背景色 / 大图 / 加载占位 / 失败 / 进度浮岛
//  V6.96.37: 从 ImmersivePhotoView.swift 抽出 — 让主 file 收敛到 chrome + body 调度
//    - 252 行 imageArea 函数体
//    - state (loadedImage/loadFailed/loadProgress/retryNonce/zoomScale/panOffset/lastZoomState)
//      + LoadTaskKey + 2 computed (isZoomed/zoomPercentText) 留主 file
//      改 private → internal (跨 extension file 访问)
//
//  V4.38.0: 异步大图加载 — photo.id 变化时 .task 自动取消旧 task
//  V6.95.1: 抽出原 ZStack body 到 imageArea (HStack 左列, chrome 在右列)
//  V6.95.11 (V-4 P2 T10): 大图缩放/平移 — Photos.app 真版 (1x=fit, 8x=最大)
//  V6.95.34 (批 1 P0-1): 改回 Color(NSColor.windowBackgroundColor) 跟 system dark/light 联动
//    之前 V6.95.6 Color.black 跟浮层割裂, 浮层像"贴图"而非"系统组件"
//  V6.95.36 (批 3 P3-1): 加载进度浮岛 "32%" — 阶段式伪进度 (0.4/0.8/1.0 三段)
//    不做真实字节级进度 (Data(contentsOf:options:progressHandler:) 在 async + URLSession 上下文不可靠)
//  V6.95.40 (comprehensive audit C.2 风险 1): 翻图时显式清空 loadedImage + loadProgress
//    修前: 旧图短暂残留 + 旧进度数字显示 (UX bug)
//  V6.95.53 (V-7 P1 P1-1): zoom 百分比智能 step — 整数 100/200/300/400 → 整数百分比
//    1.0 → "Fit" (跟 Photos 真版), 1.25/1.5/1.875 → 普通百分比
//  2026-06-29 fix (logic bug 1): retryNonce — .task(id: photo.id, retryNonce) 组合监听
//    retry 按钮修前: 死按钮 (.task 不重跑); 修后: retryNonce &+= 1 触发 task 重跑
//
//  抽出后 — image area 完全独立, 未来加 metadata overlay / annotation 时范式清楚
//
//  V6.152.1: 抽 var imageArea 主体 (252 行) → 改名 bodyContent 跨 file extension
//    跟 V6.127 PhotoCellContent+Body 范式一致
//    主 file 留 1-line wrapper { bodyContent } (协议 requirement, var imageArea)
//    0 业务改动, bodyContent 跨 file 可见
//

import SwiftUI

extension ImmersivePhotoView {
    // V6.95.1: 抽出原 ZStack body 到 imageArea, 作为 HStack 左列
    // V6.96.37: 改 internal — 跨 extension file
    // V6.152.1: 1-line wrapper, 引用 bodyContent (跨 file extension, 实际主体在 +Body.swift 同目录)
    var imageArea: some View { bodyContent }
}
