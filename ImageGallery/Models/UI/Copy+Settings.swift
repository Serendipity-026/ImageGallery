//
//  Copy+Settings.swift
//  ImageGallery
//
//  Copy enum 非 Settings 微文案 — V6.146 拆 5 file (本 file 名字误导, 实际是"详情/侧栏/工作流" 杂项段)
//    V6.41.2 起点: 抽 Copy.swift Settings 段 → Copy+Settings.swift (560 行, 名字误导)
//    V6.136 抽 3 file (V6.136.1-3): Copy+EmptyState / Copy+Storage / Copy+Models
//    V6.146 抽 5 file (V6.146.1-4): 本 file 收口到容器
//      - Copy+Settings.swift (本 file, 30 行): 头 + 关联字段 + import + extension 容器
//      - Copy+Detail.swift (V6.146.1, 43 行): V6.37.2 详情面板
//      - Copy+SettingsPage.swift (V6.146.2, 120 行): V6.37.3 Settings 真正段 + Onboarding + 快捷键速查
//      - Copy+SidebarText.swift (V6.146.3, 63 行): V6.37.4 侧栏 a11y + 智能文件夹
//      - Copy+Workflow.swift (V6.146.4, ~210 行): V6.37.5-9 5 MARK (选中操作条/筛选/网格/空态/收尾)
//    范式: enum Copy extension 跨 file 抽 (跟 V6.41.2 起点范式一致)
//    0 业务逻辑改动, 0 调用方变化 (Copy.detailXxx / Copy.settingsXxx / Copy.sidebarRowXxx / Copy.selectedCount 等直接访问 OK)
//
//  命名说明: 本 file 名字"Settings" 是历史遗留 (V6.41.2 起点), 实际包含 8 个 MARK 段中只有 V6.37.3 是真 Settings — V6.146 拆分后本 file 只剩空容器, 保留名字避免破坏 git blame / xcstrings 引用
//
//  主 file 现状 (V6.146.4): 只留 import + extension 容器 (本 enum 无新增字面量, 全部字面量在 4 个 +Xxx file)
//  后续 V6.147 候选: 拆 V6.37.9 126 行 (Models displayName / ViewModels 收尾 / Copy 修复) 到独立 file
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - 4 个 +Xxx file 的 static let / func 全部 internal, 跨 file 直接访问 OK
//

import Foundation

extension Copy {
}
