//
//  ImmersivePhotoView.swift
//  ImageGallery
//
//  沉浸式全屏看图。
//  - 黑色背景，大图居中
//  - 翻页（左/右方向键、按钮）
//  - 顶部关闭按钮（Esc 退出）
//  - 缩放：双击放大（V2.6+）
//
//  V4.57.0: 顶/底 chrome 升级 transl material pill
//    之前：LinearGradient 黑色 60% → 透明 渐变带
//    现在：Capsule + VisualEffectMaterial(.popover)——macOS Photos 实际风格
//    仿 V4.45.0 + V4.47.0 popover transl material 范式
//    （material = .popover, state = .followsWindowActiveState, blendingMode = .withinWindow）
//
//  V6.95.1 part 6 follow-up-5: 窗口细节打磨 (polish)
//    - 顶部 chrome: 内容紧凑 (索引 + 文件名 + 关闭) + .help() tooltip + 居中最大宽度
//    - 底部 chrome: 进度条对比度提升 (浅灰 base + accent tint progress)
//    - 浮层 (overlay): 圆角 12pt + 阴影 16pt + 右边距 16pt + 响应式宽度
//    - 浮层响应式: 窗口 ≥1400 ideal 360pt, 1000~1400 compact 280pt, <1000 隐藏
//    - chrome 自动隐藏: 鼠标静止 0.5s 后 chrome 淡出, 移动后显示 (follow-up-6 加快)
//    - 加载失败: 显示 retry 按钮 + 文件名, 不再仅静态 fallback
//    - 进入动画: 大图 fade-in + 浮层 slide-in-from-trailing (1 次)
//    - chrome 跟浮层互不重叠: 浮层贴右, chrome 居中或底部独立, 不冲突
//
//  V6.95.1 part 6 follow-up-11: macOS 原生感 polish (P0 + P1)
//    P0: chrome 加 1pt 高光描边 (顶 0.18 / 底 0.04), 所有 button 加 hover 反馈
//    P0: 关闭按钮 22pt circle.fill → 12pt xmark + 24pt hover 背景
//    P0: chevron 44pt circle.fill → 14pt chevron + 28pt hover 背景
//    P0: 索引 22pt → 13pt (semibold rounded), 进度条宽度 120 → 100
//    P1: 浮层 background VisualEffectMaterial → .thinMaterial (更通透)
//    P1: 浮层圆角 14pt → 10pt (macOS Inspector 真版用 8~10pt)
//
//  V6.95.1 part 6 follow-up-12: macOS 原生感 polish (P2)
//    P2-1: 大图左/右边缘 hover 翻页按钮 (QuickLook 风格) — 屏幕左右各 1/4 区域 hover 触发大圆形翻页按钮
//    P2-3: Loading shimmer 改 Photos 风格 (centered spinner + 文件名, 替代当前全图 shimmer)
//    (P2-2 contextMenu 因 sandbox 限制撤销 — 后续用 SwiftUI 原生 .contextMenu + URL 工具重新做)
//

import SwiftUI

struct ImmersivePhotoView: View {
    let photos: [Photo]
    @Binding var currentIndex: Int
    let onDismiss: () -> Void
    // V6.95.1: 详情列回调 — 删除当前 photo / 错误信息
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    // V6.96.15 (P1-3): 收藏/评分 callback — Photos 真版快捷键 f/1-5/d
    //   onFavorite: toggle 当前 photo 收藏 (Photo.isFavoriteComputed: rating >= 5)
    //   onRating: 设置当前 photo 评分 (0-5, 0 = 清除)
    //   当前 photo 解析走 currentPhoto computed (跟 onDelete 同步)
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void

    // V6.95.53 (V-7 P3 a11y 4): Reduce Motion 降级 — 监听用户系统级 "减少动态效果"
    //   用户开 Reduce Motion (系统设置 → 辅助功能 → 显示器) → 不用 withAnimation, 直接赋值
    //   Photos 真版 (macOS Sonoma+) 行为: 减少动效下 chrome 切换无淡入淡出, 立即显隐
    //   之前 line 136 用 if reduceMotion 但缺 @Environment 注入, Xcode 16 编译报
    //     "Cannot find reduceMotion in scope" (ImmersivePhotoView.swift:136)
    //   修: 加 @Environment(\.accessibilityReduceMotion) private var reduceMotion: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion: Bool

    // V6.96.37.1: 改 internal — 跨 extension file (ImmersivePhotoView+Chrome.swift)
    //   跟 V6.96.33.2 navTick 范式一致
    @State var isChromeVisible = true
    // V6.95.35 (批 2 P1-4): i 键 toggle 详情浮层 — Photos 真版 inspector toggle 行为
    //   computeOverlayWidth 在 isInspectorHidden=true 时返回 nil, 浮层消失
    @State var isInspectorHidden = false
    // V6.95.1 follow-up-5/6: chrome 自动隐藏定时器 — 鼠标静止 0.5s 后淡出 (follow-up-6 加快)
    @State var chromeHideTask: Task<Void, Never>?
    // V6.95.1 follow-up-5: 首次进入动画 — initialAppear true 时大图透明, onAppear 触发淡入
    @State private var initialAppear = true
    // V6.95.1 follow-up-12: 大图左/右边缘 hover 状态 — 触发 QuickLook 风格大圆形翻页按钮
    // V6.96.37.2: 改 internal — 跨 extension file (ImmersivePhotoView+Navigation.swift)
    //   跟 V6.96.33.2 navTick 范式一致
    @State var isHoveringLeft = false
    @State var isHoveringRight = false
    // V4.38.0: 异步大图加载——避免 4000px 大图在主线程解码卡 UI
    //   仿 PhotoGridView cell (V3.6.26) + DetailView bigImage (V4.9.5) 模式
    //   photo.id 变化时自动取消旧 task
    // V6.96.37: @State 改 internal — 跨 extension file (ImmersivePhotoView+ImageArea.swift)
    //   跟 V6.96.33.2 navTick 范式一致
    @State var loadedImage: NSImage?
    @State var loadFailed = false
    // V6.95.36 (批 3 P3-1): 加载进度 0-1 — 阶段式伪进度
    //   阶段标记: 0 启动 → 0.1 → 0.4 Data 读取完成 → 0.8 ImageIO 解码完成 → 1.0 set loadedImage
    //   不做真实字节级进度 (Data(contentsOf:options:progressHandler:) 在 async + URLSession 上下文有限制)
    //   Photos 真版: 阶段式 spinner → 缩略图 → 完整图, 不是字节级
    @State var loadProgress: Double = 0
    // 2026-06-29 fix (logic bug 1): retryNonce — retry 按钮触发 task 重跑
    //   之前: retry 只 set loadFailed=false, 但 .task(id: currentPhoto?.id) 的 id 没变
    //   SwiftUI 不会重跑 task → retry 按钮无效, 旧 loadFailed 状态被吞
    //   现在: retry 同时自增 retryNonce, .task(id: ...retryNonce) 监听, task 取消重跑
    @State var retryNonce: Int = 0
    // 2026-06-29 fix: LoadTaskKey — 包装 (UUID?, Int) 让 .task(id:) 满足 Equatable
    //   Swift 元组不自动 Equatable, 用 struct 显式实现
    // V6.96.37: 改 internal — 跨 extension file
    struct LoadTaskKey: Equatable {
        let photoID: UUID?
        let retryNonce: Int
    }
    // V6.95.11 (V-4 P2 T10): immersive 大图缩放/平移 — Photos.app 真版
    //   zoomScale: 1.0 = fit 适应窗口, > 1.0 = 实际像素放大 (最大 8x)
    //   panOffset: 缩放状态 pan 拖动偏移 (zoomScale = 1.0 时无意义)
    //   lastZoomScale: MagnificationGesture 的 start state (iOS 风格)
    //   双击切 fit ↔ 2x (Photos 真版行为), 捏合缩放, pan 拖动
    @State var zoomScale: CGFloat = 1.0
    @State var panOffset: CGSize = .zero
    @State var lastZoomScale: CGFloat = 1.0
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

    /// 当前显示的图片
    private var currentPhoto: Photo? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex]
    }
    var body: some View { bodyContent }
}
