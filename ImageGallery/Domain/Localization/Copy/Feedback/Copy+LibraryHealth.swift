import Foundation

extension Copy.Feedback {
    static let libraryHealthTitle = String(
        localized: "libraryHealthTitle",
        defaultValue: "图库健康检查"
    )
    static let libraryHealthSubtitle = String(
        localized: "libraryHealthSubtitle",
        defaultValue: "检查原始文件、元数据和项目关系，不会在扫描时修改图库。"
    )
    static let libraryHealthScan = String(localized: "libraryHealthScan", defaultValue: "开始扫描")
    static let libraryHealthScanning = String(localized: "libraryHealthScanning", defaultValue: "正在扫描…")
    static let libraryHealthCancelled = String(localized: "libraryHealthCancelled", defaultValue: "扫描已取消，图库未发生更改。")
    static let libraryHealthRepairCancelled = String(localized: "libraryHealthRepairCancelled", defaultValue: "修复已取消，未保存的更改已回滚。")
    static let libraryHealthFailed = String(localized: "libraryHealthFailed", defaultValue: "未能完成图库健康检查")
    static let libraryHealthRetry = String(localized: "libraryHealthRetry", defaultValue: "重试")
    static let libraryHealthHealthy = String(localized: "libraryHealthHealthy", defaultValue: "未发现问题")
    static let libraryHealthHealthyDetail = String(
        localized: "libraryHealthHealthyDetail",
        defaultValue: "原始文件和图库记录保持一致。"
    )
    static let libraryHealthRepairAll = String(
        localized: "libraryHealthRepairAll",
        defaultValue: "修复可安全处理的问题"
    )
    static let libraryHealthRepairConfirmTitle = String(
        localized: "libraryHealthRepairConfirmTitle",
        defaultValue: "确认修复图库问题？"
    )
    static func libraryHealthRepairConfirmMessage(count: Int) -> String {
        String.localizedStringWithFormat(
            String(
                localized: "libraryHealthRepairConfirmMessage",
                defaultValue: "将修复 %lld 个可安全处理的问题。修复成功后无法自动撤销，确定继续吗？"
            ),
            count
        )
    }
    static let libraryHealthRepairConfirmAction = String(
        localized: "libraryHealthRepairConfirmAction",
        defaultValue: "修复"
    )
    static let libraryHealthRepairing = String(localized: "libraryHealthRepairing", defaultValue: "正在修复…")
    static let libraryHealthRepairComplete = String(
        localized: "libraryHealthRepairComplete",
        defaultValue: "修复完成，已重新扫描图库。"
    )
    static let libraryHealthReadOnlyNote = String(
        localized: "libraryHealthReadOnlyNote",
        defaultValue: "扫描始终只读。缺失的原始文件不会被自动删除。"
    )
    static let libraryHealthRollbackNote = String(
        localized: "libraryHealthRollbackNote",
        defaultValue: "修复会在一次数据库事务中完成；取消或保存失败时回滚，保存成功后不提供自动撤销。"
    )
    static let libraryHealthCheckAction = String(
        localized: "libraryHealthCheckAction",
        defaultValue: "检查图库…"
    )
    static let libraryHealthManualAction = String(
        localized: "libraryHealthManualAction",
        defaultValue: "需要手动重新定位原始文件"
    )
    static let libraryHealthSafeRepair = String(
        localized: "libraryHealthSafeRepair",
        defaultValue: "可以安全修复"
    )

    static func libraryHealthIssueTitle(_ kind: LibraryHealthIssueKind) -> String {
        switch kind {
        case .missingOriginal:
            return String(localized: "libraryHealthMissingOriginal", defaultValue: "缺失的原始文件")
        case .filenameMismatch:
            return String(localized: "libraryHealthFilenameMismatch", defaultValue: "文件名记录不一致")
        case .orphanMetadata:
            return String(localized: "libraryHealthOrphanMetadata", defaultValue: "孤立的元数据记录")
        case .orphanAlbumMembership:
            return String(localized: "libraryHealthOrphanMembership", defaultValue: "失效的项目关系")
        case .invalidCaptureDateSource:
            return String(localized: "libraryHealthInvalidCaptureSource", defaultValue: "无效的拍摄时间来源")
        case .invalidRating:
            return String(localized: "libraryHealthInvalidRating", defaultValue: "超出范围的评分")
        }
    }
}
