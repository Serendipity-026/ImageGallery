//
//  MainLayoutView.swift
//  ImageGallery
//
//  最外层主布局：VStack 纵向堆叠 Split，
//  + undoManager 环境注入
//  + Toast 浮层
//  + 沉浸式全屏看图
//
//  V3.5.17：从 ContentView.swift 拆出。
//  V4.0.0: 去掉 toolbar generic 槽位（toolbar 现在用 ContentView.toolbarContent
//  暴露给外层 .toolbar { ... } modifier）；保留 pathBar 槽位供未来启用
//
//  修饰顺序严格保持原 mainLayout（不能调换）：
//  .environment → .overlay(toast) → .animation(toast)
//  → .overlay(immersive) → .animation(immersive)
//
//  V6.125 (R-13 a11y P1): 加 1 整体 a11y landmark
//    .accessibilityElement(children: .contain) + .accessibilityLabel + .isHeader
//    不加 Value — 三列结构是 static, 展开/收起点已经在 SidebarView 的 a11y value 里朗读
//    跟 V6.122 P0-a / V6.123 P0-b / V6.124 P0-c / V6.125 SidebarView / ImmersivePhotoView 整体 landmark 同 pattern
//    0 业务逻辑改动
//

import SwiftUI

struct MainLayoutView<PathBar: View, Split: View>: View {
    // 2 个子视图（generic 存储）—— toolbar 在 V4.0.0 已迁出到 native .toolbar API
    let pathBar: PathBar
    let split: Split

    // 修饰需要的 binding
    @Binding var showSidebar: Bool
    @Binding var immersivePhoto: Photo?
    @Binding var immersiveIndex: Int

    // V6.08: 沉浸式 photo 列表 snapshot——进入时 capture, 离开时清空
    //   之前传 live visiblePhotos, 沉浸中 filter 变化会让 currentIndex 越界
    //   现在 snapshot 一次, 沉浸期间用 snapshot, 稳定可预测
    @State private var immersivePhotosSnapshot: [Photo] = []

    // 修饰需要的值
    let undoManager: ImageGalleryUndoManager
    let toastQueue: [ToastInfo]
    let visiblePhotos: [Photo]

    // 修饰需要的 action
    let onImmersiveDismiss: () -> Void
    // V6.21.1 (Phase 1.2 UX polish): toast 用户主动 dismiss (close button) → caller 移除队首
    let onToastDismiss: () -> Void
    // V6.95.1: 详情列回调 (immersive 视图内删除 / 错误信息) — caller 提供
    let onImmersiveDelete: (Photo) -> Void
    let onImmersiveError: (String) -> Void
    // V6.96.15 (P1-3): 沉浸式快捷键回调 — favorite / rating
    //   onImmersiveFavorite: 透传到 ImmersivePhotoView f 键
    //   onImmersiveRating: 透传到 ImmersivePhotoView 0-5 键
    let onImmersiveFavorite: (Photo) -> Void
    let onImmersiveRating: (Photo, Int) -> Void
    // V6.95.38 (comprehensive audit K.1.2): 存储错误 banner 三件套
    //   ContentViewModel.storageErrorMessage 写入但 0 view 消费 — 加 banner 让用户能感知 data loss 风险
    let storageError: String?
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    init(
        @ViewBuilder pathBar: () -> PathBar,
        @ViewBuilder split: () -> Split,
        showSidebar: Binding<Bool>,
        undoManager: ImageGalleryUndoManager,
        toastQueue: [ToastInfo],
        immersivePhoto: Binding<Photo?>,
        immersiveIndex: Binding<Int>,
        visiblePhotos: [Photo],
        onImmersiveDismiss: @escaping () -> Void,
        // V6.21.4 (audit fix #8): 删默认 `{}` — 漏传 silent fail 隐患
        //   caller 必须传, 否则 nil pointer / 编译错误强制修复
        //   之前默认 `{}` 让 caller 漏传时 button 点了没反应, 用户感知 "X 不工作"
        onToastDismiss: @escaping () -> Void,
        // V6.95.1: 详情列回调 (immersive 视图内删除 / 错误信息) — caller 必须传
        onImmersiveDelete: @escaping (Photo) -> Void,
        onImmersiveError: @escaping (String) -> Void,
        // V6.96.15 (P1-3): 沉浸式快捷键回调 — favorite / rating
        //   onImmersiveFavorite: toggle 当前 photo 收藏 (rating 0 ↔ 5)
        //   onImmersiveRating: 直接设 rating (0-5, 0 = 清除)
        //   走 model.grid.batchSetRating 跟 V6.22.1 cell 右键 rating 同一 source
        onImmersiveFavorite: @escaping (Photo) -> Void,
        onImmersiveRating: @escaping (Photo, Int) -> Void,
        // V6.95.38: 存储错误 banner 三件套 — caller 必须传
        storageError: String?,
        onRetryStorage: @escaping () -> Void,
        onDismissStorageError: @escaping () -> Void
    ) {
        self.pathBar = pathBar()
        self.split = split()
        self._showSidebar = showSidebar
        self.undoManager = undoManager
        self.toastQueue = toastQueue
        self._immersivePhoto = immersivePhoto
        self._immersiveIndex = immersiveIndex
        self.visiblePhotos = visiblePhotos
        self.onImmersiveDismiss = onImmersiveDismiss
        self.onToastDismiss = onToastDismiss
        self.onImmersiveDelete = onImmersiveDelete
        self.onImmersiveError = onImmersiveError
        // V6.96.15: 沉浸式快捷键回调内部赋值
        self.onImmersiveFavorite = onImmersiveFavorite
        self.onImmersiveRating = onImmersiveRating
        // V6.95.38: 存储错误 banner 内部赋值
        self.storageError = storageError
        self.onRetryStorage = onRetryStorage
        self.onDismissStorageError = onDismissStorageError
    }

    var body: some View {
        VStack(spacing: 0) {
            pathBar
            split
        }
        // V3.5 Phase 2：把 undoManager 注入环境，让 DetailView 的撤销逻辑（添加/移除标签、重命名）能用
        .environment(\.undoManager, undoManager)
        // V6.95.38 (comprehensive audit K.1.2): 存储错误 banner — 顶部紧贴 status bar
        //   跟 toast 共享 .overlay(alignment: .top), SwiftUI 同位置多个 overlay 垂直堆叠
        //   优先级: banner 在 toast 下方 (banner 是不致命持久状态, toast 是临时通知)
        //   行为: storageError 非 nil 时显示, 红色 destructive 样式, 含 retry + dismiss
        .overlay(alignment: .top) {
            if let storageError {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
// V6.229 audit mark: padding 56 字面量保留 — status bar + toolbar 下方偏移量, 特殊值
                .padding(.top, 56)  // 在 status bar + toolbar 下方 (跟 toast 不重叠)
            }
        }
        .animation(Animations.springGentle, value: storageError)
        // Toast 浮层（顶部紧贴 status bar 上方）—— V5.13: 读 toastQueue.first（队首显示中）
        // V6.21.1 (Phase 1.2): padding 80pt → 8pt (紧贴顶部, Photos 范式)
        //   onToastDismiss 闭包: 用户点 X 主动 dismiss, 不等 duration auto-dismiss
        .overlay(alignment: .top) {
            if let toast = toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: onToastDismiss,
                    undoAction: toast.undoAction
                )
                .padding(.top, Spacing.md)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(Animations.springGentle, value: toastQueue.first)
        // 沉浸式全屏看图
        .overlay {
            if immersivePhoto != nil {
                ImmersivePhotoView(
                    // V6.08: 用 snapshot 不用 live visiblePhotos——避免 filter 变化时越界
                    photos: immersivePhotosSnapshot,
                    currentIndex: $immersiveIndex,
                    onDismiss: onImmersiveDismiss,
                    // V6.95.1: 详情列回调 (主窗口模型驱动)
                    onDelete: onImmersiveDelete,
                    onError: onImmersiveError,
                    // V6.96.15 (P1-3): 沉浸式 f/1-5/d/0 快捷键回调
                    onFavorite: onImmersiveFavorite,
                    onRating: onImmersiveRating
                )
                .transition(.opacity)
                .zIndex(1000)
            }
        }
        .animation(Animations.medium, value: immersivePhoto)
        // V6.08: immersivePhoto 变化时 snapshot
        //   nil → non-nil: capture 当前 visiblePhotos 给 immersive 用
        //   non-nil → nil: 清空 snapshot (避免 retain)
        //   non-nil → non-nil: 不重置 (沉浸中 user 翻页不应该 reset)
        .onChange(of: immersivePhoto) { _, newValue in
            if newValue != nil {
                immersivePhotosSnapshot = visiblePhotos
            } else {
                immersivePhotosSnapshot = []
            }
        }
        // V6.125 (R-13 a11y P1): 整体 a11y landmark
        //   .contain 保留子元素 focus (sidebar / 网格 / detail 仍可单独 focus)
        //   .isHeader — 视作整体内容容器
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yLayoutLabel)
        .accessibilityAddTraits(.isHeader)
    }
}
