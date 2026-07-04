//
//  DetailView+CardWrappers.swift
//  ImageGallery
//
//  4 个 card computed view wrapper (89 行, 1-indexed 87-157)
//  V6.96.40.1: 从 DetailView.swift 抽出 — 1 抽 71 行
//    - bigImageCard / infoCard / tagsCard / operationsCard 4 个 1-line wrapper
//    - 抽到 extension 跨 file 跟 V6.96.38 SidebarView+CRUD 范式一致 (private var → var)
//    - 未来 DetailLayout variant (immersive / split / detail-only) 复用 4 个 card 时范式清楚
//
//  V3.5.21 / V4.5.0 重写: 详情面板卡片化 (ScrollView + VStack of cards)
//  V6.129: 4 个 card body 各自抽到独立 struct (DetailBigImageCard / DetailInfoCard / DetailTagsCard / DetailOperationsCard)
//   这 4 个 wrapper 保留在主 file 是 V6.129 范式产物, 现在抽到独立 file 让主 file 收口
//  V6.58 (audit P1.3): infoCard 闭包内 capture renameTarget (← → 切换 photo 期间改错照片 bug 修)
//  V5.8 / V5.7: operationsCard 评分条 (取代"收藏"按钮) + 砍"在 Finder 中显示"留 1 删除 button
//  V6.123: operationsCard a11y hint (跟 V6.122/123 a11y landmark pattern)
//  V6.380 (P2 #2 修真根因 #7 follow-up #2): DetailView rating picker save 修真根因
//    修真根因前: photo.rating = newRating + modelContext.saveWithLog() 静默, save 失败 0 toast
//    修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed NotificationCenter
//      ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed) toast
//    范式: 跟 V6.376 CellContextMenuModifier rating 修真根因 1:1 (复用 V6.376 基础设施)
//
//  抽出后 — 主 file 只剩 struct + property + @State + body wrapper + formatDate static
//

import SwiftUI

extension DetailView {
    /// 1️⃣ 大图卡
    var bigImageCard: some View {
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
    var infoCard: some View {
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
    var tagsCard: some View {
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
    var operationsCard: some View {
        // V6.129: 抽到 DetailOperationsCard.swift 独立 struct
        DetailOperationsCard(
            onDelete: { showingDeleteConfirm = true },
            ratingRow: {
                DetailRatingPickerRow(
                    rating: photo.rating,
                    // V6.380 (P2 #2 修真根因 #7 follow-up #2): DetailView rating picker save 修真根因
                    //   修真根因前: photo.rating = newRating + modelContext.saveWithLog() 静默
                    //   修真根因后: saveWithLog(onError:) 发 .photoMetadataUpdateFailed NotificationCenter
                    //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed) toast
                    //   范式: 跟 V6.376 CellContextMenuModifier rating 修真根因 1:1 (复用 V6.376 基础设施)
                    //   toggle 语义: same star → 0 (clear), different star → n (set)
                    //   修真根因 0 业务变化: rating 业务 0 变化
                    onSet: { newRating in
                        photo.rating = newRating
                        modelContext.saveWithLog { error in
                            // toggle: newRating == 0 → clearRating, else setRating
                            let op: PhotoMetadataOperation = newRating == 0 ? .clearRating : .setRating
                            NotificationCenter.default.post(
                                name: .photoMetadataUpdateFailed,
                                object: PhotoMetadataUpdateError(operation: op, underlying: error)
                            )
                        }
                    }
                )
            }
        )
    }
}
