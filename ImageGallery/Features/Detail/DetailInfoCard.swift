//
//  DetailInfoCard.swift
//  ImageGallery
//
//  V6.129 (UI refactor): 从 DetailView.swift 抽 infoCard computed view 抽成独立 struct
//    跟 V6.115 R-15a (RatingStarsView / TagChip / FlowLayout) + V6.117 R-7 (DetailCard /
//    DetailNavButton / InfoRow) 范式一致
//
//  DetailView 之前 5 块 computed view (bigImageCard / infoCard / tagsCard / operationsCard /
//    ratingPickerRow) 都是 private var some View — view-refactor skill 规范 3 不推荐
//    抽成 internal struct 后, 单独 file 利于 SwiftUI preview + 单元测试
//
//  收益: DetailView.swift 606 → ~430 行 (-176, -29%)
//  范围: 纯 computed view 抽 struct, 0 业务逻辑改动
//  验证: 8/8 release-gate + 0 bug-scan + swiftc-parse EXIT=0
//

import SwiftUI

/// Detail panel info card: 文件名 (highlighted) + 重命名 button + 元数据 grid
///   之前 DetailView.infoCard — 整块抽成 struct
///   接收 photo + searchText (用于 HighlightedText 搜索匹配) + onRenameTap (触发 alert)
internal struct DetailInfoCard: View {
    let photo: Photo
    let searchText: String
    let onRenameTap: () -> Void

    var body: some View {
        DetailCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                // 文件名（标题级 + 重命名按钮）
                // V4.5.0: 字号 .title3.semibold → .headline（13pt semibold，窄 panel 不换行）
                //         重命名按钮 .plain → .borderless（hover 出系统圆角灰底，可识别为按钮）
                HStack(spacing: Spacing.sm) {
                    HighlightedText(text: photo.filename, query: searchText)
                        .font(Typography.headline)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        onRenameTap()
                    } label: {
                        Image(systemName: IconNames.pencil)
                            .font(Typography.body)
                    }
                    .buttonStyle(.borderless)
                    .help(Copy.renamePhotoTitle)
                    // V6.123: 重命名 button 提示动作
                    .accessibilityHint(Copy.a11yRenamePhoto)
                    .fixedSize()  // 不被 Spacer 挤压
                }

                // macOS 原生 info 面板不用 Divider，用 spacing 自然分隔

                // 元数据 grid（2 列：图标 + 内容）
                // V6.52 (design polish): row spacing xs(4) → sm(8) — 之前 4pt 太挤, 字段读起来"挤在一起"
                //   + icon font caption(11pt) → caption2(9pt) — icon 二级化, 不抢字段值
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    if let folder = photo.folder {
                        InfoRow(icon: "folder", text: folder.name)
                    }
                    if photo.width > 0 && photo.height > 0 {
                        let dim = "\(photo.width) × \(photo.height)"
                        InfoRow(icon: "ruler", text: dim, mono: true)
                    }
                    InfoRow(icon: "doc", text: FileSizeFormatter.format(photo.fileSize), mono: true)
                    InfoRow(icon: "calendar", text: DetailView.formatDate(photo.importedAt), mono: true)
                }
            }
        }
    }
}
