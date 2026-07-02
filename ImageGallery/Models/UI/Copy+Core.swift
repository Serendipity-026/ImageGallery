//
//  Copy+Core.swift
//  ImageGallery
//
//  Copy enum 核心微文案 — V6.145 拆 6 file
//    V6.41 起点: 抽 Copy.swift Core 段 → Copy+Core.swift (134 行)
//    V6.145 拆 6 file 收口:
//      - Copy+Core.swift (本 file, 39 行): 头 + 关联字段 + import + extension 容器
//      - Copy+Action.swift (V6.145.1, 46 行): 动作结果 + 错误
//      - Copy+EmptyStateText.swift (V6.145.2, 34 行): 空态 (含引导)
//      - Copy+Panel.swift (V6.145.3, 49 行): 详情面板 + 状态栏 + 设置面板
//      - Copy+Sidebar.swift (V6.145.4, 63 行): 侧栏 / 按钮 + V6.14.3 侧栏 label i18n
//      - Copy+Operation.swift (V6.145.5, ~50 行): 筛选 + 拖拽导入 + Confirm + 重复图清理 + 上下文菜单 + 计数/辅助
//    范式: enum Copy extension 跨 file 抽 (跟 V6.41 起点范式一致)
//    0 业务逻辑改动, 0 调用方变化 (Copy.imported / Copy.emptyLibrary / Copy.photoPosition / Copy.newFolder / Copy.clearAllFilters 等直接访问 OK)
//
//  主 file 现状 (V6.145.5): 只留 import + extension 容器 (本 enum 无新增字面量, 全部字面量在 5 个 +Xxx file)
//  主题归类: 动作结果+错误 (操作反馈层) / 空态 (引导层) / 详情+状态栏+设置 (面板层) / 侧栏 (导航层) / 筛选+拖拽+Confirm+重复图+上下文菜单+计数 (操作+辅助层)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - 5 个 +Xxx file 的 static let / func 全部 internal, 跨 file 直接访问 OK
//

import Foundation

extension Copy {
}
