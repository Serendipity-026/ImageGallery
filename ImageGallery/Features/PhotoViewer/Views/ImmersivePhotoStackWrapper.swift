//
//  ImmersivePhotoStackWrapper.swift
//  ImageGallery
//
//  V6.459.4 (P4 fix, 2026-07-06) 完整方案 C 架构级重做:
//
//  NavigationStack 接管 detail column 的沉浸态分支:
//    - 之前 (V6.448 → V6.459.3): PhotoDetailView 在 MainLayoutView .overlay 盖全屏
//                  sidebar 状态被遮住 (跟 Photos 真版不符)
//    - 现在: 在 NavigationSplitView detail column 内嵌 NavigationStack(path:), 用 .navigationDestination 接管
//            sidebar 持续可见, 大图查看器占 detail column 区域
//            Esc/⌘. 退栈走 .removeLast (NavigationPath 单一真相源)
//
//  范式: Photos 真版 (macOS Sonoma+) — sidebar + content + detail 三栏 NavigationSplitView
//        detail column push 沉浸态, sidebar 显隐状态由 @AppStorage 决定持续生效
//
//  唯一真相源: GridViewModel.immersivePhotoID (UUID?)
//    nil → path 为空 → detail column 显示空 stack (NavigationStack 不显示)
//    非 nil → path 有 UUID → detail column 显示 PhotoDetailView
//
//  入参:
//    - immersiveBinding: Binding<UUID?> 透传给 NavigationStack(path:) (UUID? Hashable,
//                       直接绑 @State path: NavigationPath, SwiftUI 自动桥接)
//    - snapshot: visiblePhotos 一次性 capture (避免翻页时 filter 变导致越界)
//    - onDismiss: Esc 退栈触发
//    - onDelete: 沉浸期间删除 (model.immersiveDelete, 走 model 跟 V6.95.1 part 6 一致)
//    - onError / onFavorite / onRating: 透传到 model
//
//  V6.459.4.1 (P4 fix, 2026-07-06): 修初版编译错误
//   之前 V6.459.4 第一次写时存在 4 个 Swift 错误:
//     1. `$pathBinding` not in scope — pathBinding 是 computed property,
//        SwiftUI $ projection 需要 @State/@Binding, 不能从 computed var 派生
//     2. Generic parameter 'C' could not be inferred — `return AnyView(...)` 混在
//        `guard let ... else { ... }` 里, ViewBuilder 类型推断炸
//     3. Cannot use explicit 'return' in ViewBuilder body — ViewBuilder 不允许 return
//     4. NavigationPath has no member 'first' — NavigationPath 是 type-erased,
//        必须 iterator 取首元素
//   修法:
//     - `path: NavigationPath` 改 @State — init 时从 immersiveBinding 派生初始值
//     - .onChange(of: immersiveBinding) 同步外部 push → 内部 path
//     - .onChange(of: path) 同步内部 pop → 外部 immersiveBinding = nil
//     - navigationDestination 用 `if let photo = ...` 替代 `guard let ... else { return AnyView(...) }`
//     - firstUUID helper 改用 NavigationPath.isEmpty (NavigationPath 不是 Sequence,
                //       没 reduce/first/subscript, 只暴露 count/isEmpty)
//   行为 0 改: NavigationStack 接管 detail column 范式不变, sidebar 状态持续生效
//

import SwiftUI

struct ImmersivePhotoStackWrapper: View {
    @Binding var immersiveBinding: UUID?
    let snapshot: [Photo]
    let commandTokens: PhotoDetailCommandTokens

    // V6.459.4.1: path 改 @State — 之前 V6.459.4 用 computed var 派生 Binding<NavigationPath>
    //   错在 $pathBinding 不能从 computed var 派生 (SwiftUI $ projection 需要 source-of-truth storage)
    //   修: @State path: NavigationPath, init 时根据 immersiveBinding 初始化
    //       双向同步:
    //         外部 push (model.grid.enterImmersive(id)) → immersiveBinding 变
    //           → .onChange(of: immersiveBinding) → 写 path = [id]
    //         内部 pop (Esc/⌘.) → path.removeLast → path 为空
    //           → .onChange(of: path) → 写 immersiveBinding = nil
    //       真相源仍是 GridViewModel.immersivePhotoID, path 是本地镜像
    @State private var path: NavigationPath

    // V6.459.4: onDismiss 跟之前的 onImmersiveDismiss 同语义 — 退出沉浸态清 binding
    //   caller (ContentView+MainSplitPane.swift) 透传 { model.grid.exitImmersive() }
    let onDismiss: () -> Void
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void

    // V6.459.4.1: 显式 init — @State 不能从 default value 自动初始化, 需要 custom init
    //   跟 V6.95.6 GridViewModel.viewMode 同范式 (@State 显式 init)
    init(
        immersiveBinding: Binding<UUID?>,
        snapshot: [Photo],
        commandTokens: PhotoDetailCommandTokens,
        onDismiss: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onError: @escaping (String) -> Void,
        onFavorite: @escaping (Photo) -> Void,
        onRating: @escaping (Photo, Int) -> Void
    ) {
        self._immersiveBinding = immersiveBinding
        self.snapshot = snapshot
        self.commandTokens = commandTokens
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onError = onError
        self.onFavorite = onFavorite
        self.onRating = onRating
        // V6.459.4.1: 初始 path 根据 immersiveBinding 派生 — 第一次进入 detail column 时
        //   立即有 1 个 element, NavigationStack 立刻渲染 PhotoDetailView
        if let id = immersiveBinding.wrappedValue {
            self._path = State(initialValue: NavigationPath([id]))
        } else {
            self._path = State(initialValue: NavigationPath())
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            // V6.459.4: 根 view 空 Placeholder, 实际 destination 通过 .navigationDestination 注册
            //   swift6-mode-scan: ignore empty_view_struct Color.clear 在此纯用作 NavigationStack root
            Color.clear
                .navigationDestination(for: UUID.self) { photoID in
                    // V6.459.4.1: 改 `if let photo` 替代 `guard let ... else { return AnyView(...) }`
                    //   ViewBuilder 不允许 explicit return, 而且嵌套 AnyView 会触发类型推断炸
                    //   范式: 跟 V6.95.6 GridViewModel viewMode switch 同样用 if/else if 链
                    // V6.166.34.4: 删 unused let binding — Swift 6 strict mode 报 "Value 'photo' was defined but never used"
//   之前: if let photo = snapshot.first(...) { PhotoDetailView(photos: snapshot, currentIndex: ...) }
//         photo 只用来 if-else 分支, 实际 PhotoDetailView 用 photoID (不是 photo 实例)
//   修: 用 snapshot.contains(where: ...) — 语义等价 (有 photo 才进入分支), 无 unused binding
//   行为兼容: snapshot 中找不到 photoID 时显示 EmptyView, 跟原 if let nil 等价
if snapshot.contains(where: { $0.id == photoID }) {
                        PhotoDetailView(
                            photos: snapshot,
                            commandTokens: commandTokens,
                            // V6.459.4: currentIndex 仍走 binding (PhotoDetailView 内调)
                            //   caller (MainLayoutView 之前) 已透传 binding, 这里直接绑 snapshot 的 index
                            currentIndex: Binding<Int>(
                                get: { snapshot.firstIndex(where: { $0.id == photoID }) ?? 0 },
                                set: { newValue in
                                    // currentIndex 改动 → 写真进 (Photos 真版 keyboard 翻页)
                                    if let newPhoto = snapshot[safe: newValue] {
                                        path = NavigationPath([newPhoto.id])
                                    }
                                }
                            ),
                            onDismiss: {
                                // V6.459.4.1: 改 path = NavigationPath() (清空) 而不是 path.removeLast
                                //   退栈后 path 为空 → .onChange(of: path) → immersiveBinding = nil → caller exit
                                path = NavigationPath()
                            },
                            onDelete: onDelete,
                            onError: onError,
                            onFavorite: onFavorite,
                            onRating: onRating
                        )
                    } else {
                        // V6.459.4.1: 找不到 photo 时退栈 (Photos 真版退栈 = pop navigation path)
                        //   触发 onDismiss 清除 binding
                        //   用 .task 替代 .onAppear (范式: V6.95.6 viewMode 同样用 task)
                        Color.clear.task {
                            path = NavigationPath()
                            onDismiss()
                        }
                    }
                }
        }
        // V6.459.4.1: 双向同步 — 之前 V6.459.4 用 computed var 直接桥接, 现在拆 2 个 onChange
        //   外部 push (immersiveBinding 从 nil → uuid): 写 path = NavigationPath([id])
        .onChange(of: immersiveBinding) { _, newValue in
            if let id = newValue {
                path = NavigationPath([id])
            } else {
                path = NavigationPath()
            }
        }
        //   内部 pop (path 从有 → 空): 写 immersiveBinding = nil → caller exit
        //   注意: 这条 onChange 触发后会再触发上面那条 (path 已空, 无变化)
        .onChange(of: path) { _, newPath in
            // V6.459.4.2: 用 isEmpty 判断 path 是否空
            //   之前 V6.459.4.1 用 firstUUID (reduce 取首元素) — NavigationPath 没有 reduce
            //   NavigationPath 是 type-erased opaque struct, 只暴露 count/isEmpty/append/removeLast
            //   但本 wrapper path 永远只有 0 或 1 个 UUID (push 自己控制) → isEmpty 足够
            //   范式: 跟 V6.95.16 ContentView path count 判断同模式
            if newPath.isEmpty {
                // path 为空或不含 UUID → 同步外部 binding
                if immersiveBinding != nil {
                    immersiveBinding = nil
                    onDismiss()
                }
            }
        }
    }
}

// V6.459.4.2: 删 firstUUID extension — NavigationPath 没有 reduce/first/subscript
//   之前 V6.459.4.1 用 reduce(nil) 取首元素 — 编译错 (NavigationPath 不是 Sequence)
//   修: 用 path.isEmpty 判断 (本 wrapper path 永远 0/1 个 UUID, isEmpty 足够)
//   NavigationPath 只暴露 count/isEmpty/append/removeLast/codable (SDK macOS 13+)
//   拿首元素需要 encode → decode, 太重 — 改用 SDK 暴露的 isEmpty

// V6.459.4: Photo safe subscript — 越界返 nil (跟 Photos 真版 namespace 范式一致)
//   fileprivate — 避免污染全局 Array extension, 只在本 file 内安全使用
extension Array {
    fileprivate subscript(safe index: Int) -> Element? {
        guard index >= 0, index < count else { return nil }
        return self[index]
    }
}
