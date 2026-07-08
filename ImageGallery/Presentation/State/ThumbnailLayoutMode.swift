//
//  ThumbnailLayoutMode.swift
//  ImageGallery
//
//  V6.12.12: 砍 .square 模式——5 commit 修不了 bug (.fill contentMode 下圆角/选中框)
//    V5.99.1 + V5.99.2 试过修圆角 + 选中框 (改 Radius.lg / 3pt stroke + tint)
//    V6.12.7 + V6.12.8 + V6.12.9 + V6.12.11 试过 cell bg 透明 / padding 4pt / 2pt 描边
//    V6.12.10 试过统一 contentMode = .fit (用户反对, 因为破坏 .square = .fill 裁切语义)
//    5 commit 全部失败, 用户决定: '取消按方格显示模式, 软件一直都改为按比例显示'
//    → 直接砍 .square case, 只保留 .squareFit
//  V6.462: .squareFit 的实际布局改为 fixed-column photo grid, 匹配 Photos "所有照片" 每行数量稳定。
//    → 所有 layoutMode 渲染分支变 trivial, 整 enum 简化为单 case
//
//  V5.17 → V5.47: 缩略图布局模式历史
//  - V5.17: .square (1:1 方格 + .fill 裁切 + cell card, iOS Photos.app Library 风格)
//  - V5.46: + .squareFit (曾为 1:1 方格 + .fit letterbox)
//  - V5.47: 砍 .masonry (justified row)——只留 .square / .squareFit 2 选项
//  - V6.12.12: 再砍 .square——只留 .squareFit (工作正常的模式)
//
//  V5.47 移除的 case:
//  - V6.12.12 移除的 case: .square (rawValue=0)
//    - 老用户 storedLayoutModeRaw=0 (曾选 square) → Settings.swift init() if 缺省 fallback .defaultValue (.squareFit)
//    - 老数据 rawValue=0 自动平滑回退到 .squareFit, 无需 migration
//    - 老数据 rawValue=1 (.masonry V5.47 已砍) → 已有 fallback .defaultValue 处理
//    - 老数据 rawValue=2 (.squareFit) → 直接用
//

import Foundation
import CoreGraphics

enum ThumbnailLayoutMode: Int, CaseIterable, Identifiable {
    case squareFit = 2  // macOS Photos.app "所有照片" 风格固定列数网格
                        // V6.12.13 displayName "按比例" → "网格"
                        // V6.12.14 加 case .list 后, 不再是唯一选项
                        // V5.46 NEW + V5.47 rawValue=2 兼容 + V6.12.12 保留
    case list = 3       // V6.12.14 NEW: 用户 4 次请求 '布局模式加列表选项'
                        //   选中后自动切 viewMode = .list (ContentViewModel.onLayoutModeChange)
                        //   ThumbnailLayoutMode.list 不影响 grid 视图渲染——grid viewMode 强制切 .grid
                        //   是 toolbar layout picker 上 "列表" 按钮的 hook, 让用户无需记 ⌥2 快捷键
                        //   rawValue=3——避开已删 .square (0) + 已删 .masonry (1) + 现有 .squareFit (2)

    var id: Int { rawValue }

    /// 默认使用固定列数 photo grid。
    ///   - 满行 item 数稳定
    ///   - cell 等宽等高
    ///   - 图片内容在 cell 内按比例渲染
    static let defaultValue: ThumbnailLayoutMode = .squareFit

    var displayName: String {
        switch self {
        // V6.462: 名称保留 "网格", 实际布局为 Photos "所有照片" 风格固定列数 grid。
        // V6.37.1: 走 Copy 字典让 zh-Hant/en 也能本地化
        case .squareFit: return Copy.layoutModeSquareFit
        // V6.12.14: 新增 '列表' displayName
        //   用户 4 次请求 '布局模式加列表选项'——V6.12.14 落地
        //   语义上跟 ViewMode.list 重复——但用户视角: layout picker 有 list 就能切到 list 视图
        //   内部实现: 选中 .list → ContentViewModel 切 viewMode = .list
        case .list:       return Copy.layoutModeList
        // V6.178.8a: @unknown default 兜底 — 走 .squareFit (defaultValue 范式, "网格")
        @unknown default: return Copy.layoutModeSquareFit
        }
    }

    /// V6.12.14: 2 case 后 icon 区分——square.grid.2x2 (grid) + list.bullet (list)
    var icon: String {
        switch self {
        case .squareFit: return IconNames.squareGrid2x2
        case .list:      return IconNames.listBullet
        // V6.178.8a: @unknown default 兜底
        @unknown default: return IconNames.squareGrid2x2
        }
    }

    /// 兼容旧调用点的布局参数。
    /// 真实 grid 宽度由 GridLayout + SquareLayout.cellSize(availableWidth:) 动态计算。
    ///
    /// stretchLastRow 字段已删——所有模式末行都保持 targetRowHeight (左对齐, Photos Days 风格)
    ///
    /// - Parameter rowHeight: 行高 (= thumbnailSize)
    /// - Returns: nil 表示调用方应交给 GridLayout 计算。
    func masonryParams(rowHeight: CGFloat) -> CGFloat? {
        switch self {
        case .squareFit: return nil
        case .list:      return nil
        // V6.178.8a: @unknown default 兜底
        @unknown default: return nil
        }
    }
}
