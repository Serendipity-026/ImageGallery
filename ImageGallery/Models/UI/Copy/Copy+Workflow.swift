//
//  Copy+Workflow.swift
//  ImageGallery
//
//  Copy enum 工作流层微文案 — V6.148 拆 4 file (V6.37.5-8 4 MARK 段全部抽走, 主 file 收口到容器)
//    V6.146.4 起点: 抽 V6.37.5-9 5 MARK 段 → Copy+Workflow.swift (225 行)
//    V6.147 拆 V6.37.9 5 子段 3 file (V6.147.1-3): Copy+GridAlert + Copy+Feedback + Copy+Batch
//    V6.148 拆 V6.37.5-8 4 MARK 段 3 file (本 commit 收口):
//      - Copy+Workflow.swift (本 file, 28 行): 头 + 关联字段 + import + extension 容器
//      - Copy+ActionBar.swift (V6.148.1, 41 行): V6.37.5 选中操作条 + Toast + 上下文菜单
//      - Copy+Filter.swift (V6.148.2, 36 行): V6.37.6 筛选 popover
//      - Copy+GridEmpty.swift (V6.148.3, ~55 行): V6.37.7+8 网格/列表/时间线 + 空态+圈选+批量重命名+TrashDetail hint
//    范式: enum Copy extension 跨 file 抽 (跟 V6.146.4 起点范式一致)
//    0 业务逻辑改动, 0 调用方变化 (Copy.contextMenuXxx / Copy.filterCategoryXxx / Copy.gridTitleXxx 等直接访问 OK)
//
//  死代码清理 (V6.148.3): 删 V6.37.9 MARK 头 (V6.147.3 已抽走内容, MARK 头变死代码)
//
//  主题归类: ActionBar (ActiveBar+Toast+ContextMenu) | Filter (筛选 popover) | Grid+Empty (视图展示层) | 之前 V6.147 拆的 GridAlert+Feedback+Batch (网格/反馈/批量操作层)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - 3 个 +Xxx file 的 static let / func 全部 internal, 跨 file 直接访问 OK
//

import Foundation

extension Copy {
}
