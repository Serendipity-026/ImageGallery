//
//  ContentView+ContentBody.swift
//  ImageGallery
//
//  V6.143: 拆 ContentView+ContentBody 3 file
//    - ContentView+ContentBody.swift (本 file, ~28 行): 头 + 关联字段
//    - ContentView+ContentBody+Modifiers.swift (V6.143.1, 234 行): contentBodyModifiers 主入口
//      V5.59-2 起点 (40+ 参数 modifier 解 type-check 超时), V6.130 改 BodyActions struct 收口 30 callback
//    - ContentView+ContentBody+Helpers.swift (V6.143.2, 99 行): 3 private static 启动 helper
//      onAppearTask / uitestAutoImportIfNeeded / warmupRecentThumbnails
//      V6.128 抽出, V6.95.53.11 重构 XCUITest auto-import
//
//  历史:
//    V6.123.2 起点: 抽 contentBodyModifiers + 3 helper 合 1 file (V6.121.2 +Core 范式)
//    V6.143 拆 3 file — 主 file 收口到头 + 关联字段
//
//  关联字段 (主 file + extension):
//    - ContentViewModel / GridViewModel (Models/ViewModel)
//    - Bindable<ContentViewModel> / Bindable<GridViewModel> (SwiftUI 5.10+)
//    - Photo / Folder / Tag / SmartFolder / ImportProgress (Models)
//    - BodyActions struct (ContentView+BodyActions.swift)
//    - Copy (i18n)
//    - FileManager / ModelContext (SwiftData)
//    - ImageLoader.warmupThumbnails (Utility)
//

