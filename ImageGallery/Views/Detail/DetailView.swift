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
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager  // V3.5 Phase 2

    // 所有标签
    @Query(sort: \Tag.createdAt, order: .forward) private var allTags: [Tag]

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
    @State private var showingAddTagAlert = false

    // V4.9.5: 大图 async 加载——避免同步 IO 阻塞主线程
    //   .task(id: photo.id) 自动取消旧任务，photo 变化时重载
    @State private var bigImage: NSImage?
    @State private var bigImageLoadFailed: Bool = false
    @State private var showingDeleteConfirm = false
    @State private var showingRenameAlert = false
    @State private var newTagName = ""
    @State private var newFileName = ""
    // V6.58 (audit P1.3): renameTarget 在 alert-open 时 capture 当前 photo,
    //   避免 ← → 切换 photo 后 newFileName 还指向旧照片导致 rename 错照片
    @State private var renameTarget: Photo? = nil

    var body: some View { bodyContent }

    // MARK: - 卡片组件（V3.5.21 / V4.5.0 重写）

    /// 1️⃣ 大图卡
    private var bigImageCard: some View {
        // V6.129: 抽到 DetailBigImageCard.swift 独立 struct
        DetailBigImageCard(
            photo: photo,
            bigImage: $bigImage,
            bigImageLoadFailed: $bigImageLoadFailed,
            onPrev: onPrev,
            onNext: onNext,
            canPrev: canPrev,
            canNext: canNext,
            currentIndex: currentIndex,
            totalCount: totalCount
        )
    }

    /// 2️⃣ 信息卡（文件名 + 元数据）
    private var infoCard: some View {
        // V6.129: 抽到 DetailInfoCard.swift 独立 struct
        DetailInfoCard(
            photo: photo,
            searchText: searchText,
            onRenameTap: {
                // V6.58 (audit P1.3): capture renameTarget = photo at alert-open
                //   之前 `newFileName = photo.filename` 在 photo 切换时失同步:
                //   按 ← → photo 变 B 但 newFileName 仍是 A 的名字 → 改错照片
                renameTarget = photo
                newFileName = photo.filename
                showingRenameAlert = true
            }
        )
    }

    /// 4️⃣ 标签卡
    private var tagsCard: some View {
        // V6.129: 抽到 DetailTagsCard.swift 独立 struct
        DetailTagsCard(
            photo: photo,
            onAddTagTap: {
                newTagName = ""
                showingAddTagAlert = true
            },
            onRemoveTag: { tag in removeTag(tag) }
        )
    }

    /// 5️⃣ 操作卡
    /// V5.8: 加 5 颗 ⭐ 点选条——单张照片视图直接评分
    ///   - 取代 V5.7 砍掉的"收藏"按钮——收藏 = 评分 ≥ 5
    ///   - 点击第 N 颗 → photo.rating = N；再点同一颗 → photo.rating = 0
    ///   - 视觉：实心 N 颗（systemYellow）+ 空心 (5-N) 颗（secondaryLabelColor）
    ///   - 比右键菜单 → 评分 → 1 星 快捷 3 步
    /// V5.7: 砍"收藏"和"在 Finder 中显示"两个按钮
    ///   只保留"删除"——最关键的危险操作必须显眼
    private var operationsCard: some View {
        // V6.129: 抽到 DetailOperationsCard.swift 独立 struct
        DetailOperationsCard(
            onDelete: { showingDeleteConfirm = true },
            ratingRow: {
                DetailRatingPickerRow(
                    rating: photo.rating,
                    onSet: { newRating in
                        photo.rating = newRating
                        modelContext.saveWithLog()
                    }
                )
            }
        )
    }

    /// V5.11 升级: 5 颗 ⭐ 点选条 macOS Photos 风格——hover 预览 + 视觉分层
    ///   - 实心 N 颗 (systemYellow) + 空心 (5-N) 颗 (Color.secondary.opacity(0.5))
    ///   - hover 预览: 鼠标悬停 N 颗 → 这 N 颗也显示填充（预览将要设置的评分）
    ///   - 整体高度增加 6pt: padding(.vertical, 4) → padding(.vertical, 8)——更舒展
    ///   - star 字号 22pt medium weight——比 .title2 略重，与按钮视觉一致
    ///   - label 字号 .callout → .caption2——更 subtle
    ///   仿 Photos.app 评分 popover 视觉锤
    private var ratingPickerRow: some View {
        // V6.129: 抽到 DetailOperationsCard.swift 独立 struct (跟 operationsCard 配对)
        DetailRatingPickerRow(
            rating: photo.rating,
            onSet: { newRating in
                photo.rating = newRating
                modelContext.saveWithLog()
            }
        )
    }

    // V6.152 (UI refactor follow-up): 修 V6.129 抽 5 subview 时漏改 formatDate access
    //   V6.129 CHANGELOG 写 "formatFileSize / formatDate 改 internal static (供 subview 跨 file 调用)"
    //   实际 V6.129 改 access control 时漏改 (commit 里只改 computed view 抽 subview, 没改这行 private func)
    //   DetailInfoCard.swift:67 `DetailView.formatDate(photo.importedAt)` 编译报
    //   "Cannot convert value of type '@Sendable (Date) -> String' to expected argument type 'String'"
    //   根因: 写 `DetailView.formatDate` (隐式 unbound instance method reference) 时 Swift 返回 curried 函数
    //     reference `(DetailView) -> (Date) -> String` 在 Swift 5.10+ 推成 `@Sendable (Date) -> String`,
    //     但 `InfoRow(text:)` 要 `String` (调用结果) 而非函数 reference
    //   修: `private func` → `internal static func` (跟 V6.129 设计一致)
    //   0 业务逻辑改动, 0 视觉/行为变化
    internal static func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        // V6.52 (i18n bug fix): 之前 hardcode "zh_CN" 让英文用户看中文日期格式
        //   现在用 .autoupdatingCurrent 走系统 locale — en/zh-Hans/zh-Hant 都正确
        formatter.locale = .autoupdatingCurrent
        return formatter.string(from: date)
    }

}

