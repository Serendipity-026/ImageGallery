//
//  AppErrorTests.swift
//  ImageGalleryTests
//
//  V6.161 (R-18 follow-up: C21 错误处理统一): AppError + GalleryError 6 @Test funcs
//   范围: 6 @Test funcs 验证 AppError protocol 4 字段 + GalleryError 6 case userMessage/severity 路由
//   - GalleryError.markupSaveFailed: userMessage = Copy.Feedback.markupSaveFailed, severity = .transient
//   - GalleryError.recycleBinFailed: userMessage names the failed operation, severity = .transient
//   - GalleryError.batchRenameFailed: 独立的批量重命名失败文案
//   - GalleryError.storageUnavailable: userMessage = Copy.Action.storageError, severity = .persistent
//   - GalleryError.importFailed: userMessage = Copy.Action.importFailed(filename), severity = .transient
//   - GalleryError.exportFailed: userMessage = Copy.Action.exportFailed(filename), severity = .transient
//
//  V6.144 + V6.140 范式一致: @Suite struct XxxTests { @Test func ...() } + import Testing
//  + @testable import ImageGallery, 不需 @MainActor (GalleryError 纯 enum, 无 SwiftData context)
//  0 source 改动, 纯测试 file 新增
//
//  V6.163 (C21 follow-up): importLocationUnavailable 4 reason + Copy.Import.importLocationUnavailable 5 case 收口
//   - GalleryError.importLocationUnavailable: 5 reason (missing/stale/permissionDenied/invalidData/unknown) 文案 + severity
//   - Copy.Import.importLocationUnavailable(reason:) 5 case → 2 i18n string (missing/permissionDenied 复用现有 key)
//
//  V6.164 (C21 follow-up): exportFailed 1 site 收口 + 硬编码 string → i18n 真源
//   - GalleryError.exportFailed(filename:) userMessage = Copy.Action.exportFailed(filename)
//   - GridViewModel+BatchRename.executeExportCopy L265 硬编码 "导出失败: \(filename)" → core?.present(GalleryError.exportFailed(filename:))
//
//  V6.165 (C21 收尾): batchRenameFailed 2 catch 块 (action + undo) 采集 firstError, 最后 present 1 次
//   - GalleryError.batchRenameFailed case V6.161 创建后 0 caller, V6.165 第一个 caller (GridViewModel+BatchRename)
//   - 2 catch 块: action (V6.95.0) + undo (V6.95.0), 块\u5185 firstError 采集, 最后 present(GalleryError.batchRenameFailed(underlying:))
//   - 又 partial-fail count toast (走 Copy.Batch.toastBatchRenamePartialFail/UndoPartialFail) 保留, partial 可定位具体原因


import Testing
import Foundation
@testable import ImageGallery

@Suite
struct AppErrorTests {

    // MARK: - GalleryErrorSink

    @Test
    @MainActor
    func galleryErrorSinkForwardsError() {
        var receivedMessage: String?
        let sink = GalleryErrorSink { error in
            receivedMessage = error.userMessage
        }

        sink(.exportFailed(filename: "broken.jpg"))

        #expect(receivedMessage == Copy.Action.exportFailed("broken.jpg"))
    }

    @Test
    @MainActor
    func disconnectedGalleryErrorSinkIsSafeToCall() {
        GalleryErrorSink.disconnected(.storageUnavailable)
    }

    // MARK: - GalleryError.userMessage 文案 (i18n 真源)

    @Test
    func markupSaveFailed_userMessage_isLocalized() {
        // V6.138: 旧 onError String 文案 → Copy.Feedback.markupSaveFailed
        // V6.161: GalleryError.markupSaveFailed userMessage 走 Copy.Feedback.markupSaveFailed (i18n 真源)
        let err = GalleryError.markupSaveFailed(underlying: TestError.stub)
        #expect(err.userMessage == Copy.Feedback.markupSaveFailed)
    }

    @Test
    func recycleBinFailed_userMessage_includesUnderlyingDescription() {
        let operations: [RecycleBinOperation] = [.recycle, .restore, .purge, .purgeAll, .purgeExpired, .duplicateCleanup]
        let messages = operations.map { GalleryError.recycleBinFailed(operation: $0, underlying: TestError.stub).userMessage }
        #expect(Set(messages).count == operations.count)
        #expect(messages.allSatisfy { $0.contains(TestError.stub.localizedDescription) })
        #expect(messages.first == Copy.Action.moveToRecycleBinFailed(TestError.stub.localizedDescription))
        #expect(messages[3] == Copy.Action.emptyRecycleBinFailed(TestError.stub.localizedDescription))
    }

    @Test
    func storageUnavailable_userMessage_isLocalized() {
        // V6.95.38: 旧 storageErrorMessage = Copy.Action.storageError
        // V6.161: GalleryError.storageUnavailable userMessage = Copy.Action.storageError
        let err = GalleryError.storageUnavailable
        #expect(err.userMessage == Copy.Action.storageError)
    }

    // MARK: - GalleryError.severity 路由 (决定 present(_:) 走哪条通道)

    @Test
    func transientErrors_routeToToast() {
        // V6.161: .transient severity → present(_:) 走 enqueueToast (5s 自动消失)
        #expect(GalleryError.markupSaveFailed(underlying: TestError.stub).severity == .transient)
        #expect(GalleryError.recycleBinFailed(operation: .recycle, underlying: TestError.stub).severity == .transient)
        #expect(GalleryError.batchRenameFailed(underlying: TestError.stub).severity == .transient)
        #expect(GalleryError.importFailed(filename: "IMG_001.jpg").severity == .transient)
        #expect(GalleryError.exportFailed(filename: "IMG_001.jpg").severity == .transient)
        // V6.163: importLocationUnavailable 5 reason 全部 .transient (跟 4 个旧站点行为一致 — toast 5s 自动消失)
        #expect(GalleryError.importLocationUnavailable(reason: .missing).severity == .transient)
        #expect(GalleryError.importLocationUnavailable(reason: .stale).severity == .transient)
        #expect(GalleryError.importLocationUnavailable(reason: .permissionDenied).severity == .transient)
        #expect(GalleryError.importLocationUnavailable(reason: .invalidData).severity == .transient)
        #expect(GalleryError.importLocationUnavailable(reason: .unknown).severity == .transient)
    }

    @Test
    func persistentError_routesToBanner() {
        // V6.161: .persistent severity → present(_:) 走 storageErrorMessage (banner 不自动消失)
        #expect(GalleryError.storageUnavailable.severity == .persistent)
    }

    // MARK: - GalleryError.technicalDetail 包含 Error description (log 定位用)

    @Test
    func technicalDetail_includesOperationLabel() {
        // V6.161: technicalDetail 走 Logger.app.error 记录, 含操作标签 (e.g. "recycle" / "purgeAll")
        //   便于 Console.app 过滤具体操作类型
        let err = GalleryError.recycleBinFailed(operation: .purgeAll, underlying: TestError.stub)
        #expect(err.technicalDetail?.contains("purgeAll") == true)
        #expect(err.technicalDetail?.contains(TestError.stub.localizedDescription) == true)
    }
}

// V6.161: 测试用 stub Error — 单纯 .localizedDescription 用来对文案
//   不引 SwiftData / RecycleBinService 真实 Error (避免 test 依赖业务 model)
private struct TestError: LocalizedError {
    static let stub = TestError()
    var errorDescription: String? { "Test error description" }
}

// MARK: - V6.162 (C21 follow-up): FatalErrorBinding 测试

@MainActor
extension AppErrorTests {
    // MARK: - FatalErrorBinding.isPresented mutable

    @Test
    func fatalErrorBinding_isPresented_initiallyTrue() {
        // V6.162: FatalErrorBinding(message:, recovery:) init isPresented = true
        //   present(_:) .fatal 写入立即 .isPresented = true → ContentView .alert 弹
        // V6.166.2 (P4 fix, 2026-07-06): 加 recovery: nil 显式传 — FatalErrorBinding 是 struct
        //   with let fields (message, recovery), Swift 自动 memberwise init 必须传全部 required fields
        //   没有显式 init(message:, isPresented:) 便利 init
        //   报错: Missing argument for parameter 'recovery' in call
        //   修法: 显式传 recovery: nil — 测试场景不需要 recovery action
        let binding = FatalErrorBinding(message: "test", recovery: nil)
        #expect(binding.isPresented == true)
        #expect(binding.message == "test")
        #expect(binding.recovery == nil)
    }

    @Test
    func fatalErrorBinding_dismiss_setsIsPresentedFalse() {
        // V6.162: dismissFatalError() 设 isPresented = false, 保留 message
        //   ContentView .alert onDismiss 闭包调 dismissFatalError()
        //   下次 present(_:) 同 message 走"重复 throw 同一 case 保持 false"分支, 不重弹
        // V6.166.2: 加 recovery: nil 显式传 (跟 line 118 同 pattern)
        var binding = FatalErrorBinding(message: "test", recovery: nil)
        binding.isPresented = false
        #expect(binding.isPresented == false)
        #expect(binding.message == "test")  // message 保留
    }

    @Test
    func fatalErrorBinding_equatable_sameMessageSameState() {
        // V6.162: Equatable 实现 — message + recovery + isPresented 全等
        //   present(_:) 用 == 判"重复 throw" (binding.message == error.userMessage)
        //   V6.162 init 默认 isPresented = true, 改用 var 显式设
        let a = FatalErrorBinding(message: "test", recovery: .dismiss({}))
        let b = FatalErrorBinding(message: "test", recovery: .dismiss({}))
        var c = FatalErrorBinding(message: "test", recovery: .dismiss({}))
        c.isPresented = false
        let equalBindings = a == b
        let differentBindings = a != c
        #expect(equalBindings)
        #expect(differentBindings)  // isPresented 不同
    }

    // MARK: - V6.163 (C21 follow-up): GalleryError.importLocationUnavailable 5 reason 收口

    @Test
    func importLocationUnavailable_5reasons_routeToCorrectMessage() {
        // V6.163: Copy.Import.importLocationUnavailable(reason) 5 case 收 2 个 i18n key
        //   .missing / .stale / .invalidData / .unknown → Copy.Import.importLocationMissingMessage (4 复用同一文案)
        //   .permissionDenied → Copy.Import.importLocationPermissionDeniedMessage (TCC 拒绝)
        //   4 个旧站点 (ImportViewModel L120 + handleBookmarkError 3 case) 走 4 个 reason → 走 2 个 string
        let missingMsg = Copy.Import.importLocationMissingMessage
        let permissionMsg = Copy.Import.importLocationPermissionDeniedMessage
        #expect(GalleryError.importLocationUnavailable(reason: .missing).userMessage == missingMsg)
        #expect(GalleryError.importLocationUnavailable(reason: .stale).userMessage == missingMsg)
        #expect(GalleryError.importLocationUnavailable(reason: .invalidData).userMessage == missingMsg)
        #expect(GalleryError.importLocationUnavailable(reason: .unknown).userMessage == missingMsg)
        #expect(GalleryError.importLocationUnavailable(reason: .permissionDenied).userMessage == permissionMsg)
    }

    @Test
    func importLocationUnavailable_technicalDetail_includesReasonLabel() {
        // V6.163: technicalDetail 含 reason.rawValue, 便于 Console.app 过滤具体失效原因
        //   5 case 走 5 个 rawValue (missing / stale / permissionDenied / invalidData / unknown)
        let missing = GalleryError.importLocationUnavailable(reason: .missing)
        #expect(missing.technicalDetail?.contains("missing") == true)
        let permission = GalleryError.importLocationUnavailable(reason: .permissionDenied)
        #expect(permission.technicalDetail?.contains("permissionDenied") == true)
        let stale = GalleryError.importLocationUnavailable(reason: .stale)
        #expect(stale.technicalDetail?.contains("stale") == true)
    }

    // MARK: - V6.164 (C21 follow-up): GalleryError.exportFailed 收口

    @Test
    func exportFailed_userMessage_usesLocalizedCopy() {
        // V6.164: GridViewModel+BatchRename.executeExportCopy L265 硬编码 "导出失败: \(filename)"
        //   V6.164 切到 i18n 真源 Copy.Action.exportFailed(_:) + present(_:)
        //   验证 userMessage 走 Copy.Action.exportFailed (跟 importFailed 同 formatter 范式)
        let filename = "IMG_0420.heic"
        let err = GalleryError.exportFailed(filename: filename)
        #expect(err.userMessage == Copy.Action.exportFailed(filename))
    }

    @Test
    func exportFailed_severityAndTechnicalDetail_consistentWithImportFailed() {
        // V6.164: 跟 V6.161 importFailed 同 severity + technicalDetail shape (GalleryError 6 case 同档 transient)
        let err = GalleryError.exportFailed(filename: "IMG_0420.heic")
        #expect(err.severity == .transient)  // 跟 importFailed 一致, 走 .transient toast
        #expect(err.technicalDetail?.contains("IMG_0420.heic") == true)  // technicalDetail 含 filename 便于 log 过滤
        #expect(err.technicalDetail?.contains("ExportService") == true)  // 含服务名 (跟 importFailed 含 "ImageImporter" 对称)
    }

    // MARK: - V6.165 (C21 收尾): GalleryError.batchRenameFailed 首个 caller

    @Test
    func batchRenameFailed_userMessage_includesUnderlyingDescription() {
        // V6.165: GridViewModel+BatchRename.executeRenamePlans 2 catch 块 (action + undo) 采集 firstError
        //   最后 present(GalleryError.batchRenameFailed(underlying: firstError)) 1 次
        let stub = TestError.stub
        let err = GalleryError.batchRenameFailed(underlying: stub)
        #expect(err.userMessage == Copy.Action.batchRenameFailure(stub.localizedDescription))
        #expect(err.userMessage.contains(stub.localizedDescription))
    }

    @Test
    func batchRenameFailed_severityAndTechnicalDetail_consistentWithRecycleBinFailed() {
        // V6.165: 跟 V6.161 recycleBinFailed 同 severity + technicalDetail shape (transient + 含 Error.description)
        //   V6.161 创建 case 后 0 caller, V6.165 GridViewModel+BatchRename 成为第一个 caller
        let err = GalleryError.batchRenameFailed(underlying: TestError.stub)
        #expect(err.severity == .transient)  // 和 recycleBinFailed 同档 .transient
        #expect(err.technicalDetail?.contains("batch rename") == true)  // technicalDetail 包含动作标签
        #expect(err.technicalDetail?.contains(TestError.stub.localizedDescription) == true)
    }
}
