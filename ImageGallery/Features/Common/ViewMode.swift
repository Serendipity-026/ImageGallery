//
//  ViewMode.swift
//  ImageGallery
//
//  V6.131.3: ViewMode.swift 收口
//    起点 436 行 (1 enum + 6 struct View), 收口到 27 行 (1 import + 3 file back-ref + V6.119-131 总结)
//
//  V6.119-131 13 大 ViewModel/View 拆分总结
//    - ContentViewModel         443 -> 218 (-51%)
//    - GridViewModel            484 -> 100 (-79%)
//    - ImportViewModel          369 ->  69 (-81%)
//    - Settings                 428 ->  62 (-86%)
//    - ContentView+BodyModifiers 576 ->  74 (-87%)
//    - ContentView+Body         548 ->  24 (-96%)
//    - SettingsView+Panels      542 ->  39 (-93%)
//    - MainSplitView            439 -> 222 (-49%)
//    - PhotoThumbnailView       817 -> 489 (-40%)
//    - PhotoGridView            511 -> 214 (-58%)
//    - FilterUnifiedPopoverController 494 -> 265 (-46%)
//    - ImmersivePhotoView       491 -> 136 (-72%)
//    - ViewMode                 436 ->  27 (-94%)  ← 本次
//    13 大总削减: 6578 -> 1939 (-71%), 49 commit
//
//  抽出去的 7 段 (V6.131.1-3 平行 — enum + struct View 抽 file 范式):
//    - ViewMode+Enum.swift      enum ViewMode (3 case + 3 computed property)
//    - ViewMode+List.swift      PhotoListView + PhotoListRow (2 struct)
//    - ViewMode+Timeline.swift  PhotoTimelineView + TimelineYearSection + TimelineMonthSection + TimelineThumbnail (4 struct)
//

import SwiftUI
