//
//  ThumbnailDensityTests.swift
//  ImageGalleryTests
//
//  V5.18: ThumbnailDensity 单元测试
//  验证：
//  - 5 个 case 完整（保护 ViewOptionsPopover 段 + nearest/larger/smaller 调度表）
//  - size 数值契约（.minimum 50pt / .compact 70pt / .small 110pt / .medium 200pt / .large 240pt）
//  - rawValue 稳定（@AppStorage("thumbnailSize") 用 nearest() 落 rawValue 持久化）
//  - displayName / icon 非空 + 唯一
//  - nearest() 边界 + 中间值吸附
//  - larger() / smaller() 边界（最小返回 nil，最大返回 nil）
//  - 5 档 size 单调递增
//
//  ThumbnailDensity 值语义回归
//

import Testing
import CoreGraphics
@testable import ImageGallery

struct ThumbnailDensityTests {

    // MARK: - 完整性

    @Test func allCasesCountIsFive() {
        // Five stable toolbar/settings tiers.
        #expect(ThumbnailDensity.allCases.count == 5)
    }

    @Test func idsAreUnique() {
        // ForEach Identifiable 依赖唯一 id
        let ids = ThumbnailDensity.allCases.map(\.id)
        #expect(Set(ids).count == ids.count, "id 必须唯一——ForEach 渲染依赖")
    }

    // MARK: - size 单调性 + 数值契约

    @Test func sizesAreMonotonicallyIncreasing() {
        // 5 档按 size 升序排列——larger/smaller 依赖此顺序
        let sizes = ThumbnailDensity.allCases.map(\.size)
        for i in 1..<sizes.count {
            #expect(sizes[i] > sizes[i - 1], "size 必须单调递增: \(sizes)")
        }
    }

    @Test func minimumSizeIs50pt() {
        #expect(ThumbnailDensity.minimum.size == 50)
    }

    @Test func compactSizeIs70pt() {
        #expect(ThumbnailDensity.compact.size == 70)
    }

    @Test func smallSizeIs110pt() {
        #expect(ThumbnailDensity.small.size == 110)
    }

    @Test func mediumSizeIs200pt() {
        #expect(ThumbnailDensity.medium.size == 200)
    }

    @Test func largeSizeIs240pt() {
        #expect(ThumbnailDensity.large.size == 240)
    }

    // MARK: - rawValue 契约

    @Test func rawValuesAreStable() {
        // @AppStorage("thumbnailSize") 持久化 nearest(to:) 落 rawValue
        // rawValue 改了就破坏老用户偏好——必须锁死
        #expect(ThumbnailDensity.minimum.rawValue == "minimum")
        #expect(ThumbnailDensity.compact.rawValue == "compact")
        #expect(ThumbnailDensity.small.rawValue == "small")
        #expect(ThumbnailDensity.medium.rawValue == "medium")
        #expect(ThumbnailDensity.large.rawValue == "large")
    }

    // MARK: - 显示

    @Test func displayNamesAreNonEmpty() {
        for density in ThumbnailDensity.allCases {
            #expect(!density.label.isEmpty, "\(density.rawValue) 应该有非空 label")
        }
    }

    @Test func displayNamesAreUnique() {
        // popover 段内显示——重复会让用户困惑
        let labels = ThumbnailDensity.allCases.map(\.label)
        #expect(Set(labels).count == labels.count, "label 必须唯一")
    }

    @Test func iconsAreNonEmpty() {
        for density in ThumbnailDensity.allCases {
            #expect(!density.icon.isEmpty, "\(density.rawValue) 应该有非空 icon")
        }
    }

    @Test func iconsAreUnique() {
        // 5 个 icon segment 视觉区分——重复 icon 视觉混淆
        let icons = ThumbnailDensity.allCases.map(\.icon)
        #expect(Set(icons).count == icons.count, "icon 必须唯一")
    }

    // MARK: - nearest() 吸附

    @Test func nearestPicksExactSize() {
        #expect(ThumbnailDensity.nearest(to: 50) == .minimum)
        #expect(ThumbnailDensity.nearest(to: 70) == .compact)
        #expect(ThumbnailDensity.nearest(to: 110) == .small)
        #expect(ThumbnailDensity.nearest(to: 200) == .medium)
        #expect(ThumbnailDensity.nearest(to: 240) == .large)
    }

    @Test func nearestPicksCloserTier() {
        #expect(ThumbnailDensity.nearest(to: 89) == .compact)
        #expect(ThumbnailDensity.nearest(to: 130) == .small)
        #expect(ThumbnailDensity.nearest(to: 220) == .medium)
    }

    @Test func nearestHandlesOutOfRangeValues() {
        #expect(ThumbnailDensity.nearest(to: 10) == .minimum)
        // 500pt 高于最大 → .large
        #expect(ThumbnailDensity.nearest(to: 500) == .large)
    }

    // MARK: - larger() / smaller() 边界

    @Test func largerReturnsNextTier() {
        #expect(ThumbnailDensity.larger(than: 50) == .compact)
        // .compact → .small
        #expect(ThumbnailDensity.larger(than: 70) == .small)
        // .small → .medium
        #expect(ThumbnailDensity.larger(than: 110) == .medium)
        // .medium → .large
        #expect(ThumbnailDensity.larger(than: 200) == .large)
    }

    @Test func largerReturnsNilAtMax() {
        // .large 已是最大 → ⌘+ 无下一档
        #expect(ThumbnailDensity.larger(than: 240) == nil)
    }

    @Test func smallerReturnsNextTier() {
        // .large → .medium
        #expect(ThumbnailDensity.smaller(than: 240) == .medium)
        // .medium → .small
        #expect(ThumbnailDensity.smaller(than: 200) == .small)
        // .small → .compact
        #expect(ThumbnailDensity.smaller(than: 110) == .compact)
        #expect(ThumbnailDensity.smaller(than: 70) == .minimum)
    }

    @Test func smallerReturnsNilAtMin() {
        // .minimum 已是最小 → ⌘- 无下一档
        #expect(ThumbnailDensity.smaller(than: 50) == nil)
    }

    @Test func largerSmallerRoundTrip() {
        // 任意中间档 larger 再 smaller 回到原档
        for density in ThumbnailDensity.allCases.dropFirst().dropLast() {
            let larger = ThumbnailDensity.larger(than: density.size)!
            let back = ThumbnailDensity.smaller(than: larger.size)
            #expect(back == density, "\(density) → \(larger) → \(String(describing: back))")
        }
    }

    @MainActor
    @Test func commandAvailabilityMatchesFiveTierEndpoints() {
        let minimum = MainWindowZoomAvailability.resolve(thumbnailSize: 50, isViewer: false)
        #expect(minimum.zoomIn)
        #expect(!minimum.zoomOut)
        #expect(minimum.reset)

        let defaultTier = MainWindowZoomAvailability.resolve(thumbnailSize: 200, isViewer: false)
        #expect(defaultTier.zoomIn)
        #expect(defaultTier.zoomOut)
        #expect(!defaultTier.reset)

        let maximum = MainWindowZoomAvailability.resolve(thumbnailSize: 240, isViewer: false)
        #expect(!maximum.zoomIn)
        #expect(maximum.zoomOut)
        #expect(maximum.reset)

        let viewer = MainWindowZoomAvailability.resolve(thumbnailSize: 240, isViewer: true)
        #expect(viewer.zoomIn && viewer.zoomOut && viewer.reset)
    }
}
