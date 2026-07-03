//
//  DetailView.swift
//  ImageGallery
//
//  右侧详情面板。显示当前选中图片的大图、元数据、标签管理、删除。
//  顶部带"上一张/下一张"导航，方便连续翻看。
//

//
//  DetailView.swift
//  ImageGallery
//
//  V6.115 (R-15a follow-up): 抽 3 sub-struct 到独立 file
//    - RatingStarsView (49 行) -> RatingStarsView.swift
//    - TagChip (37 行)         -> TagChip.swift
//    - FlowLayout (62 行)      -> FlowLayout.swift
//  抽完后 DetailView.swift 788 → 627 行, sub-struct 单独 file 利于 preview + 测试
//  access control: private struct RatingStarsView 改 internal (默认, 跨 file 可见)
//
//  (原 file 头保留, DetailView 主体结构不变)
//
//  V6.117 (R-7 follow-up): 抽 3 个 helper view 到独立 file
//    - detailCard<Content> (14 行)  -> DetailCard.swift
//    - detailNavButton (16 行)       -> DetailNavButton.swift
//    - infoRow (24 行)              -> InfoRow.swift
//  抽完后 DetailView.swift 642 → 588 行, helper 集中到 Views/Detail/ 利于 preview + 测试
//  跟 R-15a 同 pattern: private func/method 升级为 internal struct, 跨 file 可见
//  access control: private func → internal struct (默认, 跨 file 可见), 0 业务逻辑改动
//
//  V6.123 (R-13 a11y P0-b): 加 4-5 a11y modifier
//    - body 末尾加整体 landmark (跟 V6.122 PhotoGridView 同 pattern: .contain + Label + Value + isHeader)
//    - infoCard 重命名 button 加 .accessibilityHint(Copy.a11yRenamePhoto) 补充动作
//    - operationsCard 删除 button 加 .accessibilityHint(Copy.a11yDeletePhoto) 补充动作
//    - TagChip 已在 V6.123 段加 a11y (3 modifier: hidden decorative + combine + label)
//    0 业务逻辑改动
//
import SwiftUI
import os  // V4.9.5: Logger.imageIO for async load failure
import SwiftData
import AppKit

struct DetailView: View {
    // @Bindable 让 SwiftUI 监听 SwiftData @Model 属性的变化
    @Bindable var photo: Photo

    // SwiftData 上下文
    @Environment(\.modelContext) var modelContext  // V6.169.2: 改 internal 跨 +Mutations 访问
    @Environment(\.undoManager) var undoManager  // V3.5 Phase 2 — V6.169.1: 改 internal 跨 +Mutations extension 访问

    // 所有标签
    @Query(sort: \Tag.createdAt, order: .forward) var allTags: [Tag]  // V6.169.2: 改 internal 跨 +Mutations 访问

    // 通知父视图
    let onDelete: () -> Void
    let onPrev: () -> Void
    let onNext: () -> Void
    let canPrev: Bool
    let canNext: Bool
    let currentIndex: Int    // 1-based, 0 表示无
    let totalCount: Int
    // V6.08: 错误回调 (rename 失败等) — 父视图负责 show toast
   var onError: (String) -> Void = { _ in }
    // V6.XX: 搜索结果高亮——接收搜索文本，文件名匹配时用 accent 色标记
    var searchText: String = ""
    // V6.95.1: 沉浸式场景下大图在 ImmersivePhotoView 外部左侧列, DetailView 只渲染右侧 info 卡片
    //   true = 隐藏 bigImageCard (ImmersivePhotoView 嵌入用法)
    //   false (默认) = 渲染 bigImageCard + info 卡片 (主窗口老用法, B 之后不再用但保留 API)
    var hideBigImage: Bool = false

    // 弹窗控制
    // V6.169.20: private -> internal — +Body / +CardWrappers 跨 file 调 (V6.169.18 漏扫 @State)
    @State var showingAddTagAlert = false

    // V4.9.5: 大图 async 加载——避免同步 IO 阻塞主线程
    //   .task(id: photo.id) 自动取消旧任务，photo 变化时重载
    // V6.169.20: private -> internal — +Body / +CardWrappers 跨 file 调 (V6.169.18 漏扫 @State)
    @State var bigImage: NSImage?
    // V6.169.20: private -> internal — +Body / +CardWrappers 跨 file 调 (V6.169.18 漏扫 @State)
    @State var bigImageLoadFailed: Bool = false
    // V6.169.20: private -> internal — +Body / +CardWrappers 跨 file 调 (V6.169.18 漏扫 @State)
    @State var showingDeleteConfirm = false
    // V6.169.20: private -> internal — +Body / +CardWrappers 跨 file 调 (V6.169.18 漏扫 @State)
    @State var showingRenameAlert = false
    @State var newTagName = ""  // V6.169.5: 改 internal 跨 +Mutations 访问
    @State var newFileName = ""  // V6.169.3: 改 internal 跨 +Mutations 访问
    // V6.58 (audit P1.3): renameTarget 在 alert-open 时 capture 当前 photo,
    //   避免 ← → 切换 photo 后 newFileName 还指向旧照片导致 rename 错照片
    @State var renameTarget: Photo? = nil  // V6.169.2: 改 internal 跨 +Mutations 访问

    var body: some View { bodyContent }


}

