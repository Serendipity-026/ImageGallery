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
