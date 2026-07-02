//
//  ImmersivePhotoView.swift
//  ImageGallery
//
//  沉浸式全屏看图 (struct View 主 file)
//  - 黑色背景，大图居中
//  - 翻页（左/右方向键、按钮）
//  - 顶部关闭按钮（Esc 退出）
//  - 缩放：双击放大（V2.6+）
//
//  V6.153 拆 7 file (主 file 收口, 120 行)：
//    - ImmersivePhotoView.swift (本 file, 120 行): 头 + 关联字段 + @State stored property
//      + currentPhoto helper + var body { bodyContent } 1-line wrapper
//    - ImmersivePhotoView+Body.swift (V6.152.1, 290 行): var bodyContent (252 行) —
//      黑色背景 + 大图 + 进度条 + 浮层 + chrome overlay + 进入动画 主体
//    - ImmersivePhotoView+ImageArea.swift (V6.152.1, 41 行): 1-line wrapper
//      `var imageArea: some View { bodyContent }` (跟 V6.127 PhotoCellContent+Body 范式一致)
//    - ImmersivePhotoView+Chrome.swift (192 行): 顶/底 chrome 渲染 (索引 + 文件名 + 关闭 + 进度条)
//    - ImmersivePhotoView+ChromeStyle.swift (54 行): 顶/底 chrome transl material pill 样式
//    - ImmersivePhotoView+ZoomAndLoad.swift (131 行): 缩放手势 (双击 / 捏合 / pan) + 异步大图加载
//    - ImmersivePhotoView+Navigation.swift (94 行): 翻页 (左/右 hover 按钮 + 键盘方向键 + Esc 关闭)
//    - ImmersivePhotoView+ZoomState.swift (V6.153.1, 31 行): var isZoomed + var zoomPercentText
//      2 computed var (跟 V6.144 Copy 范式一致: 纯 computed var 抽段到独立 file)
//
//  历史里程碑：
//    V4.57.0: 顶/底 chrome 升级 transl material pill
//      之前：LinearGradient 黑色 60% → 透明 渐变带
//      现在：Capsule + VisualEffectMaterial(.popover)——macOS Photos 实际风格
//      仿 V4.45.0 + V4.47.0 popover transl material 范式
//      （material = .popover, state = .followsWindowActiveState, blendingMode = .withinWindow）
//    V6.95.1 part 6 follow-up-5: 窗口细节打磨 (polish)
//    V6.95.1 part 6 follow-up-11/12: macOS 原生感 polish (P0 + P1 + P2)
//    V6.96.15 (P1-3): 收藏/评分 callback — Photos 真版快捷键 f/1-5/d
//    V6.96.37: 改 @State internal — 跨 extension file 可见 (跟 V6.96.33.2 navTick 范式一致)
//    V6.152.1: 抽 var bodyContent → +Body.swift 跨 file (跟 V6.127 PhotoCellContent+Body 范式一致)
//    V6.153.1: 抽 var isZoomed + var zoomPercentText → +ZoomState.swift (本 file 136 → 120 行, -12%)
//
//  范式: struct View 主 file 收口, 抽 computed var 跨 file extension (V6.127 / V6.144 / V6.152.1 范式一致)
//    0 业务逻辑改动, 0 调用方变化 (ImmersivePhotoView(photos:currentIndex:onDismiss:...) 直接 init OK)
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

    /// 当前显示的图片
    private var currentPhoto: Photo? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex]
    }
    var body: some View { bodyContent }
}
