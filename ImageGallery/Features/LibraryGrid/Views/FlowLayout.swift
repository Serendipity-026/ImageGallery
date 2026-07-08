//
//  FlowLayout.swift
//  ImageGallery
//
//  V6.115 (R-15a follow-up): 从 DetailView.swift 抽 FlowLayout 独立 file
//   抽完后 DetailView.swift 788 → 627 行, sub-struct 集中到 Views/Detail/
//   (跟 R-1 Views/ 子目录化 + R-2 MainSplitToolbar 同 pattern, 0 业务逻辑改动)
//   access control: private struct FlowLayout -> internal (默认, 跨 file 可见)
//  V6.156 (UI refactor 13/?): 修 V6.115 抽 file 漏 import + 注释块错放 struct 中间 + 删坏 #Preview
//   原 file 缺 `import SwiftUI` (其他 file 走 module 隐式 import OK, FlowLayout 在 Xcode 增量编译时
//   偶发解析失败, 跟 V6.150 ContentView+Sheets.swift 修 2 symbol 漏带 / V6.153 MainSplitView 加
//   import SwiftUI / V6.150 RatingStarsView 加 import SwiftUI 同 pattern — 抽 file 漏 cross-file 依赖)
//   + 修 L7-13 V6.115 注释块错放 struct 中间 (在 sizeThatFits body 内)
//   + 删原 #Preview { DetailView(photo: Photo(...)) ... } — V6.115 时 DetailView init 还没 @Query allTags,
//     后续 V6.1xx 加 @Query 后 init 变 private + 缺 modelContext, 报
//     "'DetailView' initializer is inaccessible due to 'private' protection level" +
//     "missing argument for parameter 'allTags' in call" — Preview 早就坏, 跟 import 一起删 (本 file 纯算法 struct, 没必要 preview)
//   0 业务逻辑改动, 0 视觉/行为变化
//

import SwiftUI

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var totalHeight: CGFloat = 0
        var currentRowWidth: CGFloat = 0
        var currentRowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentRowWidth + size.width > maxWidth {
                totalHeight += currentRowHeight + spacing
                currentRowWidth = size.width + spacing
                currentRowHeight = size.height
            } else {
                currentRowWidth += size.width + spacing
                currentRowHeight = max(currentRowHeight, size.height)
            }
        }
        totalHeight += currentRowHeight
        return CGSize(width: maxWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var currentRowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX {
                x = bounds.minX
                y += currentRowHeight + spacing
                currentRowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width + spacing
            currentRowHeight = max(currentRowHeight, size.height)
        }
    }
}
