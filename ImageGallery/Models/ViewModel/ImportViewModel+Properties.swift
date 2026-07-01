//
//  ImportViewModel+Properties.swift
//  ImageGallery
//
//  V6.121.1: 抽 Import 状态字段 4 var 到独立 file
//    - importProgress: V3.6 导入进度 (current/total/inserted/failureCount/isImporting)
//    - importDuplicateCheck: V3.6 重复检测结果 (existing + newCount)
//    - pendingImportURLs: 重复检测时缓存用户待确认的 URL
//    - currentImportTask: V6.96.10 (P0-3) Task 引用 — cancelImport 中断跑了一半的导入
//    跟 audit C11 ContentView 抽 +Properties 同范式 (V6.96.43.2) — 跨 file extension
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file):
//    - main file L70-73 init
//    主 file 留顶部 back-ref (core / settings / enqueueToastHandler)
//    主 file 留 MARK 占位 (Import 状态字段 / Init / 启动导入 / 重复检测 / 实际导入)
//

import Foundation
import SwiftUI

extension ImportViewModel {
    /// V3.6 导入进度 (V5.53 搬过来——startImport/importPhotos 都需要)
    var importProgress: ImportProgress? = nil
    var importDuplicateCheck: ImageImporter.DuplicateCheckResult? = nil
    var pendingImportURLs: [URL] = []

    // V6.96.10 (P0-3): 当前 import Task 引用 — cancelImport 用来中断跑了一半的导入
    //   之前 V6.28.1: Task 是 fire-and-forget,UI 无 cancel 入口
    //   改造: startImport/runImportWithDuplicateCheck 启动时存 Task,importPhotos 完成后清
    //   取消时 task.cancel() → importPhotos 内部 checkCancellation → 退出
    @ObservationIgnored private var currentImportTask: Task<Void, Never>?
}
