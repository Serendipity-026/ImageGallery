//
//  PhotosMainWindowView+Feedback.swift
//  ImageGallery
//

import SwiftUI

extension PhotosMainWindowView {
    var feedbackOverlay: some View {
        VStack(spacing: 0) {
            statusFeedback
            Spacer(minLength: 0)
            importSessionFeedback
            exportFeedback
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.lg)
    }

    @ViewBuilder
    var statusFeedback: some View {
        VStack(spacing: Spacing.sm) {
            // Persistent storage failures take precedence over transient toasts.
            if let storageError = model.storageErrorMessage {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
                .transition(MotionTransitions.topStatus)
            } else if let toast = model.toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: onToastDismiss,
                    undoAction: toast.undoAction,
                    action: toast.action
                )
                .id(toast.id)
                .transition(MotionTransitions.topStatus)
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.storageErrorMessage
        )
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.toastQueue.first?.id
        )
    }

    @ViewBuilder
    var importSessionFeedback: some View {
        Group {
            if mode.contentMode == .library {
                if let progress = model.importVM.importProgress {
                    ImportProgressBanner(
                        progress: progress,
                        onCancel: { model.importVM.cancelImport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.importVM.importProgress != nil
        )
    }

    @ViewBuilder
    var exportFeedback: some View {
        // The `Group` is load-bearing: modifiers cannot be chained onto a bare
        // `if` statement inside a ViewBuilder — `.animation` attached to one has
        // no contextual type and fails to compile.
        Group {
            if mode.contentMode == .library {
                if let progress = model.grid.exportProgress {
                    ExportProgressBanner(
                        progress: progress,
                        onCancel: { model.grid.cancelExport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
            }
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.grid.exportProgress != nil
        )
    }

    var importMessages: some View {
        let state = model.importVM.sessionState
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("导入消息").font(Typography.headline)
                Spacer()
                Button("全部清除") { state.reports.removeAll(); state.unreadReportIDs.removeAll() }
                    .disabled(state.reports.isEmpty)
            }
            if state.reports.isEmpty {
                Text("暂无消息").foregroundStyle(Surface.textSecondary).frame(maxWidth: .infinity, minHeight: 70)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(state.reports) { report in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(importMessageSummary(report))
                                        .accessibilityIdentifier("importMessageSummary")
                                    Spacer()
                                    Button { state.reports.removeAll { $0.id == report.id }; state.unreadReportIDs.remove(report.id) } label: { Image(systemName: "xmark") }
                                        .buttonStyle(.plain).help("清除此消息").accessibilityLabel("清除此消息")
                                }
                                Text(report.finishedAt, format: .dateTime.year().month().day().hour().minute())
                                    .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                                if report.failedCount > 0 {
                                    DisclosureGroup("查看失败详情（\(report.failedCount)）") {
                                        VStack(alignment: .leading, spacing: 8) {
                                            ForEach(report.entries.filter { $0.outcome == .failed }) { entry in
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(entry.filename).font(Typography.caption.weight(.medium)).textSelection(.enabled)
                                                    Text(entry.reason ?? "导入失败").font(Typography.caption).foregroundStyle(Surface.textSecondary).textSelection(.enabled)
                                                    if let request = entry.retryRequest {
                                                        Button("重试此图片") {
                                                            showingMessages = false
                                                            NotificationCenter.default.post(
                                                                name: .pendingWebImageImport,
                                                                object: WebImageImportBatch(requests: [request])
                                                            )
                                                        }
                                                        .disabled(state.progress != nil || state.duplicateCheck != nil)
                                                        .accessibilityIdentifier("importMessageRetry")
                                                    }
                                                }.frame(maxWidth: .infinity, alignment: .leading)
                                            }
                                            if report.entries.contains(where: { $0.outcome == .failed && $0.retryRequest == nil }) {
                                                Button("重新选择文件导入…") {
                                                    showingMessages = false
                                                    model.importVM.startImport()
                                                }
                                                .disabled(state.progress != nil || state.duplicateCheck != nil)
                                                .help("重新选择需要导入的文件")
                                                .accessibilityIdentifier("importMessageSelectFiles")
                                            }
                                            if state.progress != nil || state.duplicateCheck != nil {
                                                Text(String(localized: "importRetryBusy", defaultValue: "请先完成或取消当前导入，再重试失败的图片。"))
                                                    .font(Typography.caption)
                                                    .foregroundStyle(Surface.textSecondary)
                                            }
                                        }.padding(.top, 6)
                                    }
                                }
                            }
                            Divider()
                        }
                    }
                }.frame(maxHeight: 360)
            }
        }
        .padding().frame(width: 360)
        .onAppear { state.unreadReportIDs.removeAll() }
        .onChange(of: state.reports.first?.id) { _, _ in
            if showingMessages { state.unreadReportIDs.removeAll() }
        }
    }

    func importMessageSummary(_ report: ImportReport) -> String {
        var parts: [String] = []
        if report.importedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageImported", defaultValue: "已导入 %lld 张"), report.importedCount))
        }
        if report.failedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageFailed", defaultValue: "%lld 张失败"), report.failedCount))
        }
        if report.skippedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageSkipped", defaultValue: "跳过 %lld 张"), report.skippedCount))
        }
        if report.cancelledCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageCancelled", defaultValue: "取消 %lld 张"), report.cancelledCount))
        }
        return parts.isEmpty ? String(localized: "importMessageEmptyResult", defaultValue: "没有图片需要导入") : parts.joined(separator: " · ")
    }

}
