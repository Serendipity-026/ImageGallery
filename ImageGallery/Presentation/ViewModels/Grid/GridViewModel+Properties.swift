//
//  GridViewModel+Properties.swift
//  ImageGallery
//
//  V6.169: 抽 stored property 段从主 file 报错后, 改保留 computed 段
//    之前 GridViewModel+Properties.swift 含 16 stored + 2 computed + 1 func
//    Swift 禁止 extension stored property, 16 stored 全搬回 GridViewModel.swift
//    本 file 保留 2 computed (thumbnailSize / sortOption) + 1 func (shouldThrottleShareRequest)
//  跟 V6.165 / V6.166 范式 — extension 抽业务 func / computed, 主 class 留 stored
//

import SwiftUI
import AVFoundation

extension GridViewModel {
    /// V6.79: 简化 thumbnailSize — 直接读 settings.thumbnailSize (无 live 中间层)
    ///   - toolbar slider 改 settings.thumbnailSize (持久化)
    ///   - Settings slider 删 (toolbar 接管)
    ///   - ⌘0 resetThumbnailSize() 设回默认 200 (跟 resetThumbnailSize 函数实现对应)
    /// V6.14.8 历史: 拆 stored + live 双层. V6.79 删 live 中间层 — toolbar slider 改 stored
    ///   (跟 Settings 一致), 双层冗余消除
    var thumbnailSize: CGFloat {
        get { CGFloat(settings.thumbnailSize) }
        set { settings.thumbnailSize = Double(newValue) }
    }
    /// V5.59-2: sortOption 改为 computed 绑 settings.sortOption
    var sortOption: SortOption {
        get { SortOption(rawValue: settings.sortOption) ?? .filenameAsc }
        set { settings.sortOption = newValue.rawValue }
    }

    /// V6.166.8: trimmedSearch 派生 — searchText 去掉首尾 whitespace, 给 filter 用
    ///   测试 ContentViewModelStateTests 期望 model.grid.trimmedSearch
    ///   不缓存, 0 perf cost (String trim O(n), 但 searchText 通常 < 100 chars)
    var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // V6.20.3 (code audit fix #15): share request throttle — 0.3s 内重复 ⌘⇧S 忽略
    func shouldThrottleShareRequest() -> Bool {
        let now = Date()
        if let last = lastShareRequestTime, now.timeIntervalSince(last) < 0.3 {
            return true  // throttle
        }
        lastShareRequestTime = now
        return false
    }
}
