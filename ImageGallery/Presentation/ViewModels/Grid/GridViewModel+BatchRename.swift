//
//  GridViewModel+BatchRename.swift
//  ImageGallery
//
//  V6.139 (BatchOperations 拆分): GridViewModel+BatchRename 1 file 拆 5 file
//    V6.139.1 → +Rename.swift (P4.2 批量重命名, 164 行)
//    V6.139.2 → +Rating.swift (V5.12 批量评分, 27 行)
//    V6.139.3 → +AddTag.swift (V6.95.53 批量加 tag, 38 行)
//    V6.139.4 → +Export.swift (V6.67 批量导出, 70 行)
//    V6.139.5 → +Trash.swift (V5.13 回收站, 46 行)
//    V6.139.5 → 主 file 收口 — 头注释 + 关联字段
//
//  原文件名误导 (只含重命名), 实际 5 子业务, V6.139 拆分后保留旧名作历史
//    (改名需要 Xcode 同步 + 改动 5 caller file — V6.139 暂不重命名, 留 V6.140 计划)
//
//  V6.164 (C21 follow-up): executeExportCopy 失败 toast → core?.present(GalleryError.exportFailed(filename:)) 收口
//  V6.165 (C21 收尾): batchRename 2 catch 块 (action + undo) 采集 firstError, 最后 present(GalleryError.batchRenameFailed) 1 次
//    GalleryError.batchRenameFailed case 存在 0 caller 状态修复 (V6.161 创建后 0 caller)
//    行为: errors > 0 时 1 个 partial-fail count toast + 1 个 GalleryError toast, partial 可定位具体原因
//
//  关联字段:
//    - 5 子业务 (Models/ViewModel/GridViewModel+{Rename,Rating,AddTag,Export,Trash}.swift)
//    - GridViewModel 主 struct (Models/ViewModel/GridViewModel.swift) — 跨 file extension 共享 instance
//    - selectedPhotosInVisible / allPhotos / core?.modelContext / core?.present(_:)
//      / undoManager / enqueueToastHandler / RecycleBinService (GridViewModel)
//    - Copy 字段 (Models/UI/Copy+*.swift) — i18n 文案
//    - ToastManager (Model layer) — toast 收口
//
//  主 file 现在: 空 extension GridViewModel (5 子业务全抽走, 跟 V6.137 PhotoThumbnailView 主 file 范式一致)
//    保留 import (跨 file extension 共享 instance 需要的 type, 5 子业务 file 也 import 这些)
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
}
