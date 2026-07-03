//
//  ViewMode+Timeline.swift
//  ImageGallery
//
//  V6.131.3 4-struct 合 1 file (PhotoTimelineView + TimelineYearSection + TimelineMonthSection + TimelineThumbnail)
//  V6.161 拆 4 file (主 file 收口):
//    - ViewMode+Timeline.swift (本 file, 42 行): 头 + import Foundation + import SwiftUI
//      (历史: V6.131.3 抽 4 struct 合 1 file 减少 file 数量, 跟 V6.125.3 Appearance+About+AccentSwatch 同 pattern)
//    - PhotoTimelineView.swift (V6.161.4, 71 行): struct PhotoTimelineView
//      - V3.5.20 Photos.app 风格: 年 → 月 二级分组 (主 view)
//      - 接收 photos, 按 importedAt 倒序排序 + 分组到年/月
//      - V3.6.52 改: 2 let 合并为 1 SelectionState
//    - ViewMode+TimelineYearSection.swift (V6.161.3, 57 行): struct TimelineYearSection
//      - V3.5.20 新增: Photos.app 风格的年分组
//      - 渲染年分组: 年份大标签 (40pt semibold) + 12 个 TimelineMonthSection 纵向堆叠
//      - private helper formatMonth 把 "yyyy-MM" → "May 2024" 月份标签
//    - ViewMode+TimelineMonthSection.swift (V6.161.2, 54 行): struct TimelineMonthSection
//      - V3.5.20 改: 精简, 去掉重复的年份 (年份在 YearSection 已显示)
//      - 渲染月分组: 月份标签 + 该月所有 photo 横向 grid (LazyVGrid)
//    - ViewMode+TimelineThumbnail.swift (V6.161.1, 99 行): struct TimelineThumbnail (83 行最大段)
//      - V3.5.20: 时间线视图缩略图 (跟 V3.6.26 PhotoGridView cell 范式一致)
//      - 异步大图加载 (.task + photo.id + retryNonce) 避免主线程解码卡 UI
//      - 加载失败 retry 按钮 + 占位灰底
//      - @Environment(\.colorScheme) — 暗色模式占位色变深
//
//  关联字段:
//    - Photo (Models/Photo/Photo.swift) — photos / keyDate / isFavorite
//    - formatMonth (TimelineYearSection private helper) — "yyyy-MM" → "May 2024" 月份标签
//    - Copy.dateSectionMonthLabel (Models/UI/Copy+Settings.swift) — 月份 i18n
//    - loadedImage (TimelineThumbnail @State) — 缩略图加载状态
//
//  V6.161 拆 4 file (4 commit 拆法):
//    V6.161.1: 抽 TimelineThumbnail → +TimelineThumbnail.swift (主 file 243 → 160, -34%)
//    V6.161.2: 抽 TimelineMonthSection → +TimelineMonthSection.swift (主 file 160 → 120, -25%)
//    V6.161.3: 抽 TimelineYearSection → +TimelineYearSection.swift (主 file 120 → 78, -35%)
//    V6.161.4: 抽 PhotoTimelineView → PhotoTimelineView.swift (主 file 78 → 42, -46%)
//
//  范式: 纯 struct View 整块抽到独立 file, 跟 V6.155 / V6.156 / V6.157 范式一致
//    0 业务逻辑改动, 0 调用方变化 (PhotoTimelineView(photos:onTap:) / TimelineYearSection(year:months:onTap:) 直接 init OK)
//
import Foundation
import SwiftUI
