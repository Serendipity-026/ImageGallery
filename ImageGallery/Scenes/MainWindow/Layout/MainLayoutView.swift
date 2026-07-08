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

// V6.13 起点: MainLayoutView 2 generic (PathBar, Split)
// V6.459.3 方案 C 折中版本: 加 Sidebar generic, immersive mode sidebar mock 显示
// V6.459.4 (P4 fix, 2026-07-06) 完整方案 C: 回滚 Sidebar generic
//   之前 V6.459.3: MainLayoutView 加 Sidebar 3rd generic, 沉浸态 sidebar mock 注入
//                  caller (ContentView+Layout) 传 { sidebarPane }, MainLayoutView .overlay HStack { sidebarMock; detail }
//                  副作用: 仍是 overlay 模式, sidebar 重复渲染 (split layer + overlay sidebar)
//                  Photos 真版行为 'sidebar 持续可见' 实现了, 但 sidebar 是两个 view tree copy
//   现在 V6.459.4: 删 Sidebar generic + immersiveSidebar field + immersive overlay
//                  沉浸态搬到 NavigationSplitView detail column (ContentView+MainSplitPane.swift 接管)
//                  MainLayoutView 回归 2 generic 起点, 不再管沉浸态
//   范式: 单一视图树 — PhotoDetailView 跟 sidebar 都在 NavigationSplitView 里
//         sidebar 显隐由 @AppStorage 决定持续生效
//         沉浸态不影响 sidebar 状态 (完整 Photos 真版范式)
//
// 关联字段 (变更):
//   - 删: V6.459.3 加的 `let immersiveSidebar: Sidebar` 字段
//   - 删: V6.459.3 加的 init 参数 `immersiveSidebar: () -> Sidebar`
//   - 删: V6.459.3 加的 @AppStorage(sidebarColumnWidth) (迁回 NavigationSplitView 内部 MainSplitView)
//   - 删: V6.459.3 加的 .overlay { HStack { sidebar mock; PhotoDetailView } } 整段
//   - 改: immersivePhoto/Index 仍可读 (兼容过渡) 但 caller (ContentView+Layout) 不再传入
//         — 直接从 Binding<UUID?> (immersivePhotoID) 派生, 由 ContentView+MainSplitPane.swift 的
//           ImmersivePhotoStackWrapper 接管 — caller 端 NavigationStack(path: $photoPathBinding)
struct MainLayoutView<PathBar: View, Split: View>: View {
    // 2 子视图（generic 存储）—— toolbar 在 V4.0.0 已迁出到 native .toolbar API
    let pathBar: PathBar
    let split: Split

    // 修饰需要的 binding
    // V6.459.4 (P4 fix, 2026-07-06) 完整方案 C: 删 3 个沉浸态 @Binding (immersivePhoto/Index + visiblePhotos)
    //   原因: 沉浸态搬到 NavigationSplitView detail column (ContentView+MainSplitPane.swift 接管)
    //         MainLayoutView 不再持有沉浸态, showSidebar 是唯一保留的 @Binding
    @Binding var showSidebar: Bool

    // 修饰需要的值
    let undoManager: ImageGalleryUndoManager
    let toastQueue: [ToastInfo]

    // 修饰需要的 action
    // V6.459.4: 删 6 个沉浸态回调 (onImmersiveDismiss/Delete/Error/Favorite/Rating + visiblePhotos)
    //   全部走 NavigationSplitView detail column 由 ContentView caller 处理
    // V6.21.1 (Phase 1.2 UX polish): toast 用户主动 dismiss (close button) → caller 移除队首
    let onToastDismiss: () -> Void
    // V6.95.38 (comprehensive audit K.1.2): 存储错误 banner 三件套
    //   ContentViewModel.storageErrorMessage 写入但 0 view 消费 — 加 banner 让用户能感知 data loss 风险
    let storageError: String?
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    init(
        @ViewBuilder pathBar: () -> PathBar,
        @ViewBuilder split: () -> Split,
        // V6.459.4: 删 V6.459.3 加的 immersiveSidebar: () -> Sidebar 参数
        //   原因: 完整方案 C — 沉浸态搬到 NavigationSplitView detail column, MainLayoutView 不管沉浸态
        showSidebar: Binding<Bool>,
        undoManager: ImageGalleryUndoManager,
        toastQueue: [ToastInfo],
        // V6.459.4 (P4 fix, 2026-07-06): 删 8 个沉浸态 init 参数 (immersivePhoto/Index/visiblePhotos + 5 callbacks)
        //   完整方案 C: MainLayoutView 不再持有沉浸态 (沉浸态搬到 NavigationSplitView detail column)
        //   V6.21.4 (audit fix #8): 删默认 `{}` — 漏传 silent fail 隐患
        //   caller 必须传, 否则 nil pointer / 编译错误强制修复
        onToastDismiss: @escaping () -> Void,
        // V6.95.38: 存储错误 banner 三件套 — caller 必须传
        storageError: String?,
        onRetryStorage: @escaping () -> Void,
        onDismissStorageError: @escaping () -> Void
    ) {
        self.pathBar = pathBar()
        self.split = split()
        // V6.459.4: 删 9 行沉浸态字段赋值 (immersivePhoto/Index/visiblePhotos/6 callbacks)
        self._showSidebar = showSidebar
        self.undoManager = undoManager
        self.toastQueue = toastQueue
        self.onToastDismiss = onToastDismiss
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
        // V6.459.4 (P4 fix, 2026-07-06) 完整方案 C: 删 V6.459.3 加的 .overlay { HStack { sidebar mock; detail } }
        //   之前 V6.448: .overlay { PhotoDetailView (Color.black 全屏黑底) } — sidebar 总被遮住
        //   V6.459.3 折中: .overlay { HStack { sidebar mock; detail } } — 解决了 sidebar 视觉问题, 但 MainLayoutView 持有 sidebar pane (重复渲染)
        //   现在 V6.459.4: 沉浸态完全搬到 NavigationSplitView detail column (ContentView+MainSplitPane.swift ImmersivePhotoStackWrapper)
        //                  MainLayoutView 不再持有沉浸态 (immersivePhoto/Index/PhotoDetailView 全部走开)
        //   视觉/行为完全等价 Photos 真版:
        //     - sidebar 显隐走 @AppStorage, 大图查看期间 toolbar toggle 仍可用
        //     - 大图查看器在 NavigationSplitView detail column (跟 sidebar/content 同棵 view tree)
        //     - sidebar 持续可见 vs 大图查看器占位 由 NavigationSplitView 自动协同
        //   MainLayoutView 职责回到 V6.13 起点: pathBar + split + toast/banner overlay, 0 沉浸态
        // V6.459.4 (P4 fix, 2026-07-06): 删 V6.08 .onChange(of: immersivePhoto) snapshot
        //   原因: immersivePhoto/visiblePhotos 字段都被删, snapshot 也失去意义
        //   沉浸态搬到 NavigationSplitView 之后, snapshot 由 caller (ContentView+MainSplitPane) 接管
        //   Photos 真版: NavigationStack path 直接驱动 .navigationDestination, 不需 snapshot
        // V6.125 (R-13 a11y P1): 整体 a11y landmark
        //   .contain 保留子元素 focus (sidebar / 网格 / detail 仍可单独 focus)
        //   .isHeader — 视作整体内容容器
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yLayoutLabel)
        .accessibilityAddTraits(.isHeader)
    }
}
