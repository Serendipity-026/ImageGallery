//
//  BoxSelectionOverlay.swift
//  ImageGallery
//
//  V3.7.1: ⌥+drag 框选视觉层
//  之前 BoxSelectionGesture 没视觉反馈, 用户不知道框选生效
//  加 2pt accent border + 半透明 accent 填充
//  范式: macOS Photos / Finder 文件框选一致
//
//  V6.22.9: 砍"已选 N 张" floating label
//   - 之前 drag 期间显示 "已选 N 张" 让用户误以为**实时**选中
//     (cell.selectedIDs 在 drag 时不变, 只 onEnded 才设置 — 跟 Photos.app 一致)
//   - 但 "已选 N 张" 视觉强暗示 cell 已经被选中, 用户期望框完才选 (实际行为)
//   - 删 label: drag 期间只显示 rect, 无数字误导
//   - 选区反馈在 onEnded 之后: detail panel / toolbar 显示
//
//  V6.22.9: 改用 ZStack(alignment: .topLeading) + .offset(x: rect.minX, y: rect.minY)
//   - 之前用 .position(x: rect.midX, y: rect.midY) 视觉滞后 1-2pt (用户反馈 'marquee 不跟鼠标')
//   - offset 从 ZStack origin (即 photoGrid 命名空间的 (0,0)) 平移 rect,
//     跟 drag.value.location 在同一坐标空间, 像素级对齐
//

import SwiftUI

struct BoxSelectionOverlay: View {
    let rect: CGRect
    // V6.95.50 (P0-A): inRectCellFrames — 框范围内 cell 列表, 实时高亮
    //   Photos 范式: drag 期间 cell 视觉变色 (跟最终选中态一致), 让用户清楚"哪些会被选"
    let inRectCellFrames: [CellFrame]
    // V6.95.50 (P0-B): cursorPoint — 当前 cursor 位置, badge 跟随
    //   Photos 范式: floating badge 在 cursor 附近 (cursor 右下 10pt), 不是固定框右上
    let cursorPoint: CGPoint?
    // V6.95.3 (visual V-1.1): colorScheme 注入 — 暗色下选区走 Surface.selectedDark (0.22)
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // V6.95.50 (P0-A + P0-B): box select 跟 Photos 真版对齐
        //   P0-A: drag 期间 cell 实时高亮 (in-rect cell accent 0.18 fill, 跟 cell selected 视觉一致)
        //         之前 V6.22.9 砍 "已选 N 张" label 是因为 drag 期间 cell 不变色 → 视觉误导
        //         现在 cell 实时变色, label 文案改 "已选 N 张" 不再误导
        //   P0-B: floating badge 跟 cursor (cursor 右下 10pt), 不是固定框右上
        //         Photos 真版: badge 在 mouse 附近, 视觉锤"框在动, 数字也跟着"
        //   4 角 dot handles + 0.10 accent fill + 2pt stroke 保持
        ZStack(alignment: .topLeading) {
            // fill — accent 0.10 opacity 跟 cell selectedLight 同, 视觉一致
// V6.229 audit mark: cornerRadius 2 字面量保留 — 选中框微圆角 (跟 Spacing.xxs=2 同值), 4 角 dot handles 视觉范式保留
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.accentColor.opacity(0.10))
                .frame(width: rect.width, height: rect.height)
                // 描边 — 2pt accent 实线 (跟 Photos/Finder 1.5-2pt 一致)
                .overlay {
                    // V6.229 audit mark: cornerRadius 2 字面量保留 — 选中框微圆角 (跟 Spacing.xxs=2 同值), 4 角 dot handles 视觉范式保留
                    RoundedRectangle(cornerRadius: 2)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                }
                .offset(x: rect.minX, y: rect.minY)

            // V6.95.50 (P0-A): drag 期间 in-rect cell 实时高亮 — Photos 范式
            //   之前: drag 期间 cell 不变色, 视觉说"框是框" 实际"选" 看不到
            //   现在: 框内 cell 实时 accent 0.18 fill (跟 cell .multi selected 视觉一致)
            //   drag 完 release → cell 选中状态生效, fill 停留 (因为 cell 真的被选中)
            //   视觉锤: "框里的就是会被选中的" 一目了然
            ForEach(inRectCellFrames, id: \.id) { cell in
                    // V6.229 audit mark: cornerRadius 2 字面量保留 — 选中框微圆角 (跟 Spacing.xxs=2 同值), 4 角 dot handles 视觉范式保留
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor.opacity(0.18))
                    .frame(width: cell.frame.width, height: cell.frame.height)
                    .offset(x: cell.frame.minX, y: cell.frame.minY)
            }

            // 4 角 dot handles (6pt 圆形) — 准确度视觉反馈
            //   Photos 真版有, 方便用户对齐 cell 中心
            ForEach(0..<4) { idx in
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 6, height: 6)
                    .offset(
                        x: rect.minX + (idx % 2 == 0 ? 0 : rect.width) - (idx % 2 == 0 ? 0 : 6),
                        y: rect.minY + (idx < 2 ? 0 : rect.height) - (idx < 2 ? 0 : 6)
                    )
            }

            // V6.95.50 (P0-B): floating badge 跟 cursor, 文案改 "已选 N 张"
            //   Photos 范式: badge 在 cursor 附近 (cursor + 10pt, -10pt offset)
            //   文案: V6.22.9 砍"已选 N 张" 是因为 drag 期间 cell 不变色 (误导)
            //         现在 P0-A cell 实时变色, 视觉跟语义一致, 用"已选 N 张" 不再误导
            //   样式: accent fill 实心 + 白色 semibold 11pt + 4pt corner radius
            if let cursor = cursorPoint {
                Text("\(Copy.marqueeCountLabel) \(inRectCellFrames.count)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, Spacing.xsPlus)
// V6.229 audit mark: padding 3 字面量保留 — badge 11pt semibold 内部紧凑 padding, Photos 范式
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.xs)
                            .fill(Color.accentColor)
                    )
                    // P0-B: cursor 附近 (cursor + 12pt, -28pt) — badge 在 cursor 右下角
                    //   -28pt 是因为 badge 高度 ~18pt + 10pt 间距, badge 顶部不会盖住 cursor
                    .offset(
                        x: cursor.x + 12,
                        y: cursor.y - 28
                    )
            }
        }
        .allowsHitTesting(false)
    }
}