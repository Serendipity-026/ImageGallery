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

    var body: some View {
        // V3.5.21：详情面板卡片化 — ScrollView + VStack of cards
        // V4.16.0: 加 .contextMenu——右击 detail panel 任意位置可复制
        //   contextMenu 提供"复制"1 个补充 action（不重复 operationsCard）
        //   V6.95.19 (V-6 P0 T3): 清过时注释 — operationsCard 实际只剩"评分条 + 删除"
        //     V5.7 砍收藏 + Finder 按钮, V5.8 加评分条 — 注释说的"3 高频按钮"已不存在
        //
        // V4.24.0: 完整 Photos 风格——去 4 card 容器视觉分隔
        //   ↑ V4.5.0 注释 "分隔靠外层 VStack(spacing: Spacing.md) 自然间距"——这本身造成
        //     4 个 card 像漂浮的 4 个独立卡片
        //   ↑ macOS Photos 实际：单长滚动区 + sections 用 Divider 分隔（无 VStack spacing）
        //   ↑ 1️⃣ 大图 0 padding 紧贴 detail panel 边缘（顶/底 0）——Photos 风格顶部大图
        //   ↑ 2️⃣ 3️⃣ 4️⃣ sections 间 Divider 分隔，无 VStack spacing
        //   ↑ sections 内 padding 保留（info/tags/operations 元数据呼吸空间）
        // V4.27.0: ScrollView 改 ScrollViewReader——切换 photo 自动滚到大图顶部
        // V4.35.0: 加顶层 GeometryReader 限 bigImageCard 高度 = visible 60%
        //   V4.30.0 失误: 顶层 GeometryReader 限高 0.55 + image 双方向 fit
        //     → image 撑满 width (500pt) + 高度限 → 拉伸右溢出
        //   V4.32.0 失误: image 内 GeometryReader 嵌套 + HStack + Spacer
        //     → Image 撑满 HStack width → 拉伸右溢出
        //   V4.34.0 失误: 撤回嵌套 + image 单方向 fit (.frame(maxWidth: .infinity))
        //     → image 撑满父 width (detail panel ~500pt)
        //     → 实际 visible width < 500pt → 右溢出被切
        // V4.35.0 修复: 顶层 GeometryReader 限高 bigImageCard 0.60 × visible
        //   + image 内 GeometryReader 读 bigImageCard 实际尺寸
        //   + image maxWidth/Height 按 bigImageCard 实际尺寸 (双方向受约束)
        //   + aspectRatio(.fit) min 缩放
        //   image 不超 detail panel 实际可见 right 边界 + 高度 ≤ bigImageCard 高度
        // V6.52 (design polish): 删 3 个内 Divider — V4.24.0 注释说 "sections 间 Divider 分隔",
        //   实际造成 4 个 section 看起来像平级. Photos 真版无内 Divider, 靠 Spacing.lg 自然分组
        //   现在: 大图 (60%) + spacing.lg + [info+tags+operations] 1 个 VStack 内部 spacing.md
        VStack(alignment: .leading, spacing: 0) {
            // 1️⃣ 大图区（layoutPriority 让图片占满可用空间，元数据区自然高度）
            //   V6.95.1: 沉浸式场景 hideBigImage=true 跳过 (大图在 ImmersivePhotoView 左列)
            if !hideBigImage {
                bigImageCard
                    .layoutPriority(1)
            }

            VStack(alignment: .leading, spacing: Spacing.lg) {
                // 2️⃣ 信息区（文件名 + 元数据）
                infoCard

                // 3️⃣ 标签区
                tagsCard

                // 4️⃣ 操作区
                operationsCard
            }
            .padding(.top, Spacing.lg)
        }
        // V6.123 (a11y P0-b): detail 整体 a11y landmark
        //   .contain 保留 child focus (TagChip / RatingStarsView a11y 不受影响)
        //   VoiceOver 进 detail 时朗读 "图片详情, 第 N 张, 共 M 张, 标题" 1 次
        //   跟 V6.122 PhotoGridView V6.123 a11y landmark 同 pattern
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yDetailLabel)
        .accessibilityValue(
            totalCount > 0
                ? Copy.photoPosition(current: currentIndex, total: totalCount)
                : ""
        )
        .accessibilityAddTraits(.isHeader)
        // V4.1.0d: 改用 .regularMaterial——与侧栏、主工具栏统一
        //   整个控制区 = 半透明毛玻璃；主区 = opaque canvas（照片焦点）
        // V4.21.0: 撤回 V4.18.0 .glassEffect(.regular)——同 SidebarView
        //   macOS 26 单 view glassEffect 视觉副作用未消除
        // V4.35.x 修复: idealWidth 320 + maxWidth 400——和 columnLayout detailMin 340 协调
        //   旧仅 minWidth: 280 → 列宽可能扩到 480 但 detail panel 自身没边界 → 内容溢出
        // V6.12.4: .regularMaterial → .bar——跟 sidebar / statusBar 统一 chrome 强度
        //   4 种强度混用 (.bar/.regularMaterial/.popover/.titlebar) → 现在 3 种 (持久 chrome 全 .bar)
        .background(.bar)
        .frame(minWidth: 280, idealWidth: 340, maxWidth: 480)
        .alert(Copy.newTag, isPresented: $showingAddTagAlert) {
            TextField(Copy.tagNamePlaceholder, text: $newTagName)
            Button(Copy.cancel, role: .cancel) {}
            Button(Copy.create) { createAndAddTag() }
        }
        .alert(Copy.renamePhotoTitle, isPresented: $showingRenameAlert) {
            TextField(Copy.newFileNamePlaceholder, text: $newFileName)
            Button(Copy.cancel, role: .cancel) {}
            Button(Copy.confirm) { renamePhoto() }
        } message: {
            Text(Copy.renameHint)
        }
        .confirmationDialog(
            Copy.deleteConfirmTitle,
            isPresented: $showingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(Copy.delete, role: .destructive) { deletePhoto() }
            Button(Copy.cancel, role: .cancel) {}
        } message: {
            // V5.51: "图馆" → "图库" typo 修复 + 走 Term.photo + Term.library 字典
            // V6.12.19: 整条 message 也入库（用 %@ 接受 Term 插值）
            Text(Copy.deletePhotoConfirmWithTerms(photo: Term.photo, library: Term.library))
        }
        // V4.16.0: 右击 detail panel 任意位置 → 复制（与 operationsCard 不重复）
        .contextMenu {
            Button {
                // NSPasteboard 复制 photo.fileURL（URL promise——接受方读原文件）
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.writeObjects([photo.fileURL as NSURL])
            } label: {
                Label(Copy.copyAction, systemImage: "doc.on.doc")
            }
        }
    }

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


    // ─── 移除标签（V3.5 Phase 2：支持撤销）───
    private func removeTag(_ tag: Tag) {
        undoManager?.registerAction(
            description: Copy.undoRemoveTag(tag.name)
        ) {
            photo.tags.removeAll { $0.id == tag.id }
            modelContext.saveWithLog()
        } undo: {
            photo.tags.append(tag)
            modelContext.saveWithLog()
        }
    }

    // ─── 重命名（V3.5 Phase 2：支持撤销 + 同步文件磁盘）───
    // V6.58 (audit P1.3): 用 renameTarget (alert-open 时 capture) 而非当前 photo
    //   修复 ← → 切换 photo 期间 alert 还在 → 改错照片数据丢失 bug
    private func renamePhoto() {
        // V6.58: renameTarget 可能为 nil (用户 alert 中 dismiss 但仍点 confirm 边角案例)
        //   防御性 fallback 用 photo (虽然逻辑上不该发生)
        let target = renameTarget ?? photo
        let trimmed = newFileName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != target.filename else { return }

        // 快照：旧文件名 + 旧 URL (基于 renameTarget, 不是 photo)
        let oldFilename = target.filename
        let oldURL = target.fileURL
        let newURL = oldURL.deletingLastPathComponent().appendingPathComponent(trimmed)

        // V6.95.0: 避免重名时给用户提示 (之前静默 return 让用户困惑)
        if FileManager.default.fileExists(atPath: newURL.path) && newURL != oldURL {
            onError(Copy.renameTargetExists(trimmed))
            return
        }

        undoManager?.registerAction(
            description: Copy.undoRename(trimmed)
        ) {
            // V6.08: 文件 rename 失败不能静默——之前 try? + 写 SwiftData → 孤儿文件
            //   失败: 不更新 target.filename/fileURL, 弹 toast 通知用户
            do {
                try FileManager.default.moveItem(at: oldURL, to: newURL)
                target.filename = trimmed
                target.fileURL = newURL
                modelContext.saveWithLog()
            } catch {
                onError(Copy.renameFailed(trimmed))
            }
        } undo: {
            // 撤销：磁盘重命名回 + SwiftData 回滚
            do {
                try FileManager.default.moveItem(at: newURL, to: oldURL)
                target.filename = oldFilename
                target.fileURL = oldURL
                modelContext.saveWithLog()
            } catch {
                // 撤销失败: 文件状态跟 SwiftData 不一致——只能提示用户
                onError(Copy.renameFailed(oldFilename))
            }
        }
    }

    // ─── 创建并添加标签（V3.5 Phase 2：支持撤销）───
    private func createAndAddTag() {
        let trimmed = newTagName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        // 先确定要添加的 tag（已存在的 or 新建的）
        let tagToAdd: Tag
        if let existing = allTags.first(where: { $0.name == trimmed }) {
            if photo.tags.contains(where: { $0.id == existing.id }) {
                return  // 已经加过了
            }
            tagToAdd = existing
        } else {
            let randomColor = TagColors.presets.randomElement() ?? "#5B8FF9"
            let newTag = Tag(name: trimmed, colorHex: randomColor)
            modelContext.insert(newTag)
            tagToAdd = newTag
        }

        // V3.5 Phase 2：注册撤销
        undoManager?.registerAction(
            description: Copy.undoAddTag(tagToAdd.name)
        ) {
            photo.tags.append(tagToAdd)
            modelContext.saveWithLog()
        } undo: {
            photo.tags.removeAll { $0.id == tagToAdd.id }
            modelContext.saveWithLog()
        }
    }

    // ─── 删除图片（V3.6：走 RecycleBinService.recycle，移到回收站）───
    private func deletePhoto() {
        RecycleBinService(storage: .shared, modelContext: modelContext).recycle(photo)
        onDelete()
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

