//
//  DetailView+Body.swift
//  ImageGallery
//
//  Detail body (109 行, 1-indexed 85-193)
//  V6.96.39.1: 从 DetailView.swift 抽出 — 1 抽 109 行
//    - var body: some View { bodyContent } (1-line wrapper) 留主 file
//    - var bodyContent 移到 extension (跨 file computed property 范式)
//    - SwiftUI 5.10+ 允许: protocol requirement body 在主 type, bodyContent 在 extension 是普通 computed property
//    - 跟 V6.96.37 detailChrome / V6.96.33 MainSplitView 抽 navigationSection 范式一致
//
//  body 段: 大图 0 padding + info/tags/operations 3 cards + a11y landmark + .bar background + 3 alert + 1 contextMenu
//  0 业务代码改动, 0 视觉/行为变化
//

import SwiftUI

extension DetailView {
    var bodyContent: some View {
    var bodyContent: some View {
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
                Label(Copy.copyAction, systemImage: IconNames.docOnDoc)
            }
        }
    }
    }
}
