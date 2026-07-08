//
//  Copy+UI.swift
//  ImageGallery
//
//  Copy enum UI 微文案 — V6.144 拆 5 file
//    V6.41.1 起点: 抽 Copy.swift UI 段 → Copy+UI.swift (248 行)
//    V6.144 拆 5 file 收口:
//      - Copy+UI.swift (本 file, 36 行): 头 + 关联字段 + import + extension 容器
//      - Copy+Accessibility.swift (V6.144.1, 130 行): a11y 段 (V6.22.2 P2 #8)
//      - Copy+Menu.swift (V6.144.2, 47 行): ViewMode + 应用菜单 + Confirm + 输入框 (V5.50-4)
//      - Copy+Toolbar.swift (V6.144.3, 80 行): 排序 + View 菜单 + 工具栏 (V5.50-5/6/7)
//      - Copy+ContextMenu.swift (V6.144.4, ~75 行): 上下文菜单 + 详情 + 详情错误 toast + 批量重命名 + 智能文件夹 (V5.50-8 / V6.08 / P4.2 / P4.1.1)
//    范式: enum Copy extension 跨 file 抽 (跟 V6.41 Copy+Core / V6.41.1 Copy+UI 范式一致)
//    0 业务逻辑改动, 0 调用方变化 (Copy.accessibilityXxx / Copy.viewModeXxx 等直接访问 OK)
//
//  主 file 现状 (V6.144.4): 只留 import + extension 容器 (本 enum 无新增字面量, 全部字面量在 4 个 +Xxx file)
//  主题归类: a11y 标签 (用户感知层) / 视图模式+菜单+Confirm+输入框 (视图层 UI) / 排序+View 菜单+工具栏 (操作层 UI) / 上下文菜单+详情+toast+批量重命名+智能文件夹 (动作层 UI)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - 4 个 +Xxx file 的 static let / func 全部 internal, 跨 file 直接访问 OK
//

import Foundation

extension Copy {
}
