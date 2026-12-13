import Foundation

extension Copy {
    // MARK: - NP-1201 待整理工作台

    static let triageWorkspaceTitle = String(
        localized: "triageWorkspaceTitle",
        defaultValue: "整理未归档照片"
    )
    static let triageWorkspaceStart = String(
        localized: "triageWorkspaceStart",
        defaultValue: "开始整理"
    )
    static let triageWorkspaceContinue = String(
        localized: "triageWorkspaceContinue",
        defaultValue: "继续整理"
    )
    static let triageWorkspaceComplete = String(
        localized: "triageWorkspaceComplete",
        defaultValue: "本轮整理已完成"
    )
    static func triageWorkspaceProgress(completed: Int, total: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "triageWorkspaceProgress",
                defaultValue: "已整理 %1$lld / %2$lld"
            ),
            completed,
            total
        )
    }
    static func triageWorkspaceRemaining(_ count: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "triageWorkspaceRemaining",
                defaultValue: "剩余 %lld 张"
            ),
            count
        )
    }
    /// Short toolbar label that stays legible when AppKit compresses items.
    static let workspaceProgressLabel = String(
        localized: "workspaceProgressLabel",
        defaultValue: "已整理"
    )

    // MARK: - NP-1202 导入收件箱

    static let importInboxTitle = String(
        localized: "importInboxTitle",
        defaultValue: "导入完成"
    )
    static let importInboxDetails = String(
        localized: "importInboxDetails",
        defaultValue: "查看结果"
    )
    static let importInboxDismiss = String(
        localized: "importInboxDismiss",
        defaultValue: "关闭"
    )
    static let importInboxContinueOrganizing = String(
        localized: "importInboxContinueOrganizing",
        defaultValue: "继续整理"
    )
    static let importInboxImported = String(
        localized: "importInboxImported",
        defaultValue: "已导入"
    )
    static let importInboxSkipped = String(
        localized: "importInboxSkipped",
        defaultValue: "已跳过"
    )
    static let importInboxFailed = String(
        localized: "importInboxFailed",
        defaultValue: "失败"
    )
    static let importInboxCancelled = String(
        localized: "importInboxCancelled",
        defaultValue: "已取消"
    )
    static func importInboxSummary(imported: Int, skipped: Int, failed: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "importInboxSummary",
                defaultValue: "导入 %1$lld · 跳过 %2$lld · 失败 %3$lld"
            ),
            imported,
            skipped,
            failed
        )
    }

    static let importProgressPreparing = String(
        localized: "importProgressPreparing",
        defaultValue: "正在准备导入"
    )
    static let importProgressCancelling = String(
        localized: "importProgressCancelling",
        defaultValue: "正在取消导入"
    )
    static let importProgressCancel = String(
        localized: "importProgressCancel",
        defaultValue: "取消"
    )
    static func importProgressSummary(current: Int, total: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "importProgressSummary",
                defaultValue: "正在导入 %1$lld / %2$lld"
            ),
            current,
            total
        )
    }

    // MARK: - NP-1206 批量信息面板

    static let batchInfoTitle = String(localized: "batchInfoTitle", defaultValue: "批量信息")
    static let batchInfoSelectionSection = String(localized: "batchInfoSelectionSection", defaultValue: "已选照片")
    static let batchInfoSelectionCount = String(localized: "batchInfoSelectionCount", defaultValue: "数量")
    static let batchInfoMixedValue = String(localized: "batchInfoMixedValue", defaultValue: "混合")
    static let batchInfoNoneValue = String(localized: "batchInfoNoneValue", defaultValue: "无")
    static let batchInfoNoItems = String(localized: "batchInfoNoItems", defaultValue: "暂无可用项目")
    static let batchInfoApplyDateHint = String(localized: "batchInfoApplyDateHint", defaultValue: "日期不同，输入框显示首项日期；修改将应用到所有已选素材。")
    static let batchInfoSharedDateHint = String(localized: "batchInfoSharedDateHint", defaultValue: "修改会应用到所有已选素材，可从“编辑”菜单撤销。")
    static let batchInfoShowHelp = String(localized: "batchInfoShowHelp", defaultValue: "显示所选照片的信息")
    static let batchInfoSelectionRequired = String(localized: "batchInfoSelectionRequired", defaultValue: "批量信息需要选择至少两张照片")

    // MARK: - NP-1203 可视化筛选

    static let activeFiltersTitle = String(
        localized: "activeFiltersTitle",
        defaultValue: "当前筛选"
    )
    static let activeFiltersClear = String(
        localized: "activeFiltersClear",
        defaultValue: "全部清除"
    )
}
